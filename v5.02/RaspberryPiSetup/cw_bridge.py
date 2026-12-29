#!/usr/bin/env python3
"""M5ATOM RemoteKeyer CW ブリッジ  v2.05

シリアルモード (M5ATOMLite / 旧バージョン互換):
    python3 cw_bridge.py /dev/ttyUSBx
    python3 cw_bridge.py --mode serial /dev/ttyUSBx

USB-NCMモード (M5ATOMS3Lite):
    python3 cw_bridge.py --mode ncm [SERVER_NCM_IP]
    python3 cw_bridge.py --mode ncm               # デフォルト: 192.168.7.1

PC キーイングモード (Wifi_Rig_CW Server を使わず、リグの USB ポートの RTS/DTR で打鍵する):
    python3 cw_bridge.py --mode keying --line rts /dev/ttyUSBx

USB-NCM モードについて:
    ATOM S3 Lite サーバーが USB-NCM デバイスとして Pi に接続されます。
    Pi が USB ホストとなり、DHCP で 192.168.7.2 を取得します。
    cw_bridge は UDP でサーバー (192.168.7.1:8888) と直接通信します。
    シリアル通信は不要です。
"""
import argparse
import collections
import heapq
import json
import os
import queue
import signal
import socket
import threading
import time
import sys

UDP_CLIENT_PORT = 8889   # iOS/Android/クライアントアプリ向けポート
UDP_SERVER_PORT = 8888   # M5 Server への UDP ポート (WiFi・NCM 共通)
BAUD            = 115200
PING_INTERVAL   = 5.0
STATUS_FILE     = "/tmp/cw_bridge_status.json"
SHIFT_FILE      = "/tmp/cw_tx_shift_hz"  # api.py が書くシフト値ファイル
RIGCTLD_HOST    = "localhost"
RIGCTLD_PORT    = 4532


# ─────────────────────────────────────────────────────────────────────────────
# TX シフト VFO 制御
# ─────────────────────────────────────────────────────────────────────────────
_vfo_lock       = threading.Lock()
_vfo_saved_rx   = 0       # 0 = シフト未適用
_restore_timer  = None


def _rigctld(cmd: str) -> str:
    """rigctld (localhost:4532) にコマンドを送り応答を返す。失敗時は空文字。"""
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        s.settimeout(2.0)
        s.connect((RIGCTLD_HOST, RIGCTLD_PORT))
        s.sendall((cmd + "\n").encode())
        resp = s.recv(256).decode(errors="replace")
        s.close()
        return resp.strip()
    except Exception:
        return ""


def _get_tx_shift_hz() -> int:
    try:
        with open(SHIFT_FILE) as f:
            return int(f.read().strip())
    except Exception:
        return 0


def _apply_vfo_shift():
    """キーON時にVFOをTX周波数へ移動。既にシフト済みなら何もしない。"""
    global _vfo_saved_rx
    with _vfo_lock:
        if _vfo_saved_rx != 0:
            return
        shift = _get_tx_shift_hz()
        if shift == 0:
            return
        freq_str = _rigctld("f")
        try:
            rx_freq = int(freq_str.split("\n")[0].strip())
        except Exception:
            return
        if rx_freq == 0:
            return
        _rigctld(f"F {rx_freq + shift}")
        _vfo_saved_rx = rx_freq
        print(f"[cw_bridge] VFO shift {rx_freq} -> {rx_freq + shift} ({shift:+d}Hz)", flush=True)


def _restore_vfo_now():
    global _vfo_saved_rx
    with _vfo_lock:
        saved = _vfo_saved_rx
        _vfo_saved_rx = 0
    if saved:
        _rigctld(f"F {saved}")
        print(f"[cw_bridge] VFO restored to {saved}", flush=True)


def _schedule_restore():
    global _restore_timer
    _cancel_restore()
    t = threading.Timer(1.0, _restore_vfo_now)
    t.daemon = True
    t.start()
    _restore_timer = t


def _cancel_restore():
    global _restore_timer
    t = _restore_timer
    _restore_timer = None
    if t:
        t.cancel()


def handle_key_shift(is_on: bool):
    """キー状態変化ごとに呼ぶ。ON=シフト適用、OFF=1秒後に復元。"""
    if is_on:
        _cancel_restore()
        _apply_vfo_shift()
    else:
        with _vfo_lock:
            shifted = _vfo_saved_rx != 0
        if shifted:
            _schedule_restore()

# ─────────────────────────────────────────────────────────────────────────────
# ユーティリティ
# ─────────────────────────────────────────────────────────────────────────────
def write_status(synced: bool, offset_ms: float = 0, max_late_ms: float = 0):
    tmp = STATUS_FILE + ".tmp"
    try:
        with open(tmp, 'w') as f:
            json.dump({"synced": synced, "offset_ms": offset_ms,
                       "max_late_ms": max_late_ms, "t": time.time()}, f)
        os.replace(tmp, STATUS_FILE)
    except Exception:
        pass

# ─────────────────────────────────────────────────────────────────────────────
# USB-NCM モード
# ─────────────────────────────────────────────────────────────────────────────
def run_ncm(server_ncm_ip: str):
    """ATOM S3 Lite サーバーと UDP で直接通信する UDP リレー。
    クライアント (iOS/Android) → Pi:8889 → Server NCM:8888 → Pi → クライアント
    Server が SYNC・PONG を UDP で処理するため Pi での変換は不要。"""

    print(f"[cw_bridge] NCM モード起動: Server={server_ncm_ip}:{UDP_SERVER_PORT}", flush=True)

    # クライアント向けソケット (iOS/Android アプリから受信)
    client_sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    client_sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    try:
        client_sock.bind(("0.0.0.0", UDP_CLIENT_PORT))
    except Exception as e:
        print(f"[cw_bridge] bind 失敗: {e}", flush=True)
        sys.exit(1)
    client_sock.settimeout(0.05)

    # サーバー向けソケット (NCM インタフェース経由で ATOM S3 Lite と通信)
    server_sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    server_sock.settimeout(0.05)

    last_client_addr = [None]
    addr_lock = threading.Lock()
    active = [True]

    # Server → Client 転送スレッド
    def server_to_client():
        while active[0]:
            try:
                data, _ = server_sock.recvfrom(64)
                with addr_lock:
                    ca = last_client_addr[0]
                if ca:
                    client_sock.sendto(data, ca)
                    if data and data[0] == 0xFE:
                        print("[cw_bridge] PONG → Client", flush=True)
                    elif len(data) == 9 and data[0] == 0xE1:
                        print("[cw_bridge] SYNC resp → Client", flush=True)
            except socket.timeout:
                pass
            except Exception as e:
                if active[0]:
                    print(f"[cw_bridge] server_to_client エラー: {e}", flush=True)

    t = threading.Thread(target=server_to_client, daemon=True)
    t.start()

    print(f"[cw_bridge] UDP :{UDP_CLIENT_PORT} → {server_ncm_ip}:{UDP_SERVER_PORT}", flush=True)
    write_status(True, 0)

    # Client → Server 転送メインループ
    while True:
        try:
            data, addr = client_sock.recvfrom(64)
        except socket.timeout:
            continue
        except Exception as e:
            print(f"[cw_bridge] recv エラー: {e}", flush=True)
            break

        with addr_lock:
            last_client_addr[0] = addr

        try:
            server_sock.sendto(data, (server_ncm_ip, UDP_SERVER_PORT))
        except Exception as e:
            print(f"[cw_bridge] server 送信エラー: {e}", flush=True)
            continue

        # キー状態でVFOシフト処理 (TX shift)
        if len(data) == 10 and data[0] in (0x00, 0x01):
            handle_key_shift(data[0] == 0x01)
            print(f"[cw_bridge] KEY {'ON' if data[0]==0x01 else 'OFF'} → Server", flush=True)
        elif len(data) == 5 and data[0] == 0xE0:
            print(f"[cw_bridge] SYNC req → Server", flush=True)
        elif len(data) == 1 and data[0] == 0xFF:
            print(f"[cw_bridge] PING → Server", flush=True)

    active[0] = False
    client_sock.close()
    server_sock.close()
    print("[cw_bridge] NCM 停止", flush=True)

# ─────────────────────────────────────────────────────────────────────────────
# シリアルモード (M5ATOMLite / 旧バージョン互換)
# ─────────────────────────────────────────────────────────────────────────────
def run_serial(dev: str):
    """シリアル経由で ATOM Lite サーバーと通信するブリッジ。
    元の実装と同一の動作。"""
    try:
        import serial as pyserial
    except ImportError:
        print("[cw_bridge] pyserial が見つかりません: pip install pyserial", flush=True)
        sys.exit(1)

    print(f"[cw_bridge] シリアルモード起動: {dev}", flush=True)
    try:
        ser = pyserial.Serial()
        ser.port      = dev
        ser.baudrate  = BAUD
        ser.bytesize  = pyserial.EIGHTBITS
        ser.parity    = pyserial.PARITY_NONE
        ser.stopbits  = pyserial.STOPBITS_ONE
        ser.timeout   = 0.5
        ser.dtr       = False
        ser.rts       = False
        ser.open()
        time.sleep(0.1)
        ser.reset_input_buffer()
        print("[cw_bridge] シリアル OK", flush=True)
    except Exception as e:
        print(f"[cw_bridge] シリアルオープン失敗: {e}", flush=True)
        sys.exit(1)

    write_lock  = threading.Lock()
    max_late_ms = [0]
    _server_offset_ms = [None]

    def _write_status_local(synced):
        write_status(synced, _server_offset_ms[0] or 0, max_late_ms[0])

    def _sync_clock():
        req = bytes([0xE0, 0x00, 0x00, 0x00, 0x00])
        try:
            with write_lock:
                ser.reset_input_buffer()
                t_send = time.time()
                ser.write(req); ser.flush()
            resp  = ser.read(9)
            t_recv = time.time()
            if len(resp) == 9 and resp[0] == 0xE1:
                server_ms  = int.from_bytes(resp[5:9], 'big')
                rtt_ms     = (t_recv - t_send) * 1000
                midpoint   = server_ms - rtt_ms / 2
                pi_mid_ms  = (t_send + t_recv) / 2 * 1000
                _server_offset_ms[0] = midpoint - pi_mid_ms
                print(f"[cw_bridge] SYNC ok server_ms={server_ms} rtt={rtt_ms:.1f}ms "
                      f"offset={_server_offset_ms[0]:.0f}ms", flush=True)
                return True
            print(f"[cw_bridge] SYNC 応答不正 len={len(resp)}", flush=True)
            return False
        except Exception as e:
            print(f"[cw_bridge] SYNC エラー: {e}", flush=True)
            return False

    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    try:
        sock.bind(("0.0.0.0", UDP_CLIENT_PORT))
    except Exception as e:
        print(f"[cw_bridge] bind 失敗: {e}", flush=True)
        sys.exit(1)
    sock.settimeout(0.01)
    print(f"[cw_bridge] UDP :{UDP_CLIENT_PORT} リッスン中", flush=True)

    for _ in range(3):
        if _sync_clock(): break
        time.sleep(0.5)

    def ping_loop():
        while True:
            time.sleep(PING_INTERVAL)
            ok = _sync_clock()
            _write_status_local(ok)

    threading.Thread(target=ping_loop, daemon=True).start()

    GUARD_MS = 20
    print(f"[cw_bridge] UDP :{UDP_CLIENT_PORT} → {dev}", flush=True)

    while True:
        try:
            data, addr = sock.recvfrom(16)
        except socket.timeout:
            continue
        except Exception as e:
            print(f"[cw_bridge] recv エラー: {e}", flush=True)
            break

        if len(data) == 5 and data[0] == 0xE0:
            if _server_offset_ms[0] is not None:
                pi_now_ms    = int(time.time() * 1000)
                server_now   = int(pi_now_ms + _server_offset_ms[0]) & 0xFFFFFFFF
                resp = bytes([0xE1]) + data[1:5] + server_now.to_bytes(4, 'big')
                sock.sendto(resp, addr)
                print(f"[cw_bridge] SYNC tunnel server_now_ms={server_now}", flush=True)

        elif len(data) == 10 and data[0] in (0x00, 0x01):
            handle_key_shift(data[0] == 0x01)
            trx_byte       = data[1] if data[1] in (0x01, 0x02) else 0x01
            android_fire   = int.from_bytes(data[2:10], 'big')
            if android_fire > 1 and _server_offset_ms[0] is not None:
                pi_now_ms  = int(time.time() * 1000)
                server_now = int(pi_now_ms + _server_offset_ms[0])
                if android_fire <= 0xFFFFFFFF:
                    server_fire = android_fire
                    mode_str    = "M5ms"
                else:
                    server_fire = int(android_fire + _server_offset_ms[0])
                    mode_str    = "Ams"
                if server_fire < server_now + GUARD_MS:
                    late = server_now - server_fire
                    if late > 0 and late > max_late_ms[0]: max_late_ms[0] = late
                    server_fire = server_now + GUARD_MS
                print(f"[cw_bridge] KEY {'ON' if data[0]==0x01 else 'OFF'} "
                      f"{mode_str}={android_fire}", flush=True)
                pkt = bytes([data[0], trx_byte]) + server_fire.to_bytes(8, 'big')
            else:
                pkt = bytes([data[0], trx_byte]) + bytes(7) + b'\x01'
            with write_lock:
                try:
                    ser.write(pkt)
                except Exception as e:
                    print(f"[cw_bridge] write エラー: {e}", flush=True)

    sock.close(); ser.close()
    print("[cw_bridge] シリアル停止", flush=True)

# ─────────────────────────────────────────────────────────────────────────────
# PC キーイングモード (v2.05)
# ─────────────────────────────────────────────────────────────────────────────
KEY_MAX_ON_SEC  = 3.0      # 押しっぱなしの上限 (Wifi_Rig_CW Server の MAX_ON_DURATION と同じ)
KEY_MAX_WAIT_MS = 6000     # これより先の時刻は信用しない (アプリの遅延設定は最大5秒)


class LineKeyer:
    """予定時刻どおりにキーを上げ下げする。set_line(bool) が実際の信号線を動かす。"""

    def __init__(self, set_line, on_change=None):
        self._set = set_line
        self._on_change = on_change
        self._q = []
        self._seq = 0
        self._seen = collections.deque(maxlen=64)
        self._cv = threading.Condition()
        self._on = False
        self._on_since = 0.0
        self._last_write = 0.0
        self.max_late_ms = 0
        self.stopped = False
        self.error = None

    @staticmethod
    def now_ms() -> int:
        """アプリに返す「Server の時刻」(32bit)"""
        return int(time.monotonic() * 1000) & 0xFFFFFFFF

    def add(self, is_on: bool, op: int):
        """op: 実行時刻。32bit 以内なら now_ms() の時計、それより大きければ UNIX 時刻(ms)、1 以下ならすぐ。"""
        with self._cv:
            if op > 1:
                if (is_on, op) in self._seen:      # 欠落に備えて同じものが5回届く
                    return
                self._seen.append((is_on, op))
            if op <= 1:
                wait = 0
            elif op <= 0xFFFFFFFF:
                wait = ((op - self.now_ms() + 0x80000000) & 0xFFFFFFFF) - 0x80000000
            else:
                wait = op - int(time.time() * 1000)
            if not -KEY_MAX_WAIT_MS < wait < KEY_MAX_WAIT_MS:
                wait = 20                           # 時計が合っていない
            if wait < 0:
                self.max_late_ms = max(self.max_late_ms, -wait)
            self._seq += 1
            heapq.heappush(self._q, (time.monotonic() + wait / 1000.0, self._seq, is_on))
            self._cv.notify()

    def _write(self, on: bool, now: float):
        self._set(on)
        self._last_write = now

    def step(self) -> float:
        """今すべきことをして、次に起きるまでの秒数を返す。_cv を持って呼ぶ。"""
        now = time.monotonic()
        while self._q and self._q[0][0] <= now:
            _, _, on = heapq.heappop(self._q)
            if on != self._on:
                self._write(on, now)
                self._on = on
                if on:
                    self._on_since = now
                if self._on_change:
                    self._on_change(on)
        wait = 1.0
        if self._on:
            left = self._on_since + KEY_MAX_ON_SEC - now
            if left <= 0:
                print("[cw_bridge] 押しっぱなしの上限 → キーを上げる", flush=True)
                self._write(False, now)
                self._on = False
                if self._on_change:
                    self._on_change(False)
            else:
                wait = left
        elif now - self._last_write >= 1.0:
            # 送信中の回り込みで「上げる」が届かなかった場合に備え、上げた状態を送り直す
            self._write(False, now)
        if self._q:
            wait = min(wait, self._q[0][0] - now)
        return max(0.0, wait)

    def run(self):
        try:
            with self._cv:
                while not self.stopped:
                    self._cv.wait(self.step())
        except OSError as e:
            self.error = e
            print(f"[cw_bridge] 信号線を操作できません: {e}", flush=True)

    def stop(self):
        self.stopped = True
        try:
            self._set(False)
        except OSError:
            pass


def _open_key_line(dev: str, line: str):
    """ポートを開き、RTS と DTR の両方を OFF にする。返り値は信号線を動かす関数。
    開いた瞬間は OS が両方を ON にするので、ほかの設定より先に OFF にする。"""
    import fcntl
    import struct
    import termios
    both = struct.pack("I", termios.TIOCM_RTS | termios.TIOCM_DTR)
    mask = struct.pack("I", termios.TIOCM_RTS if line == "rts" else termios.TIOCM_DTR)
    fd = os.open(dev, os.O_RDWR | os.O_NOCTTY | os.O_NONBLOCK)
    fcntl.ioctl(fd, termios.TIOCMBIC, both)
    try:
        at = termios.tcgetattr(fd)
        at[2] = (at[2] | termios.CLOCAL | termios.HUPCL) & ~termios.CRTSCTS   # 終了時に両方 OFF になる
        termios.tcsetattr(fd, termios.TCSANOW, at)
        fcntl.ioctl(fd, termios.TIOCMBIC, both)
    except termios.error as e:
        print(f"[cw_bridge] termios: {e}", flush=True)

    def set_line(on: bool):
        fcntl.ioctl(fd, termios.TIOCMBIS if on else termios.TIOCMBIC, mask)
    return set_line


def run_keying(dev: str, line: str):
    """アプリからの打鍵 (UDP 8889) を受け、リグの USB ポートの RTS/DTR で直接打つ。
    時刻合わせ (E0/E1) には、Wifi_Rig_CW Server の代わりにこのプログラムが答える。"""
    print(f"[cw_bridge] PC キーイングモード起動: {dev} {line.upper()}", flush=True)
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    try:
        sock.bind(("0.0.0.0", UDP_CLIENT_PORT))
        set_line = _open_key_line(dev, line)
    except OSError as e:
        print(f"[cw_bridge] 開始できません: {e}", flush=True)
        write_status(False)
        sys.exit(1)

    shift_q = queue.Queue()        # VFO の移動は時間がかかるので、打鍵を待たせない
    def shift_loop():
        while True:
            handle_key_shift(shift_q.get())
    threading.Thread(target=shift_loop, daemon=True).start()

    keyer = LineKeyer(set_line, shift_q.put)

    def quit_(*_):
        keyer.stop()
        write_status(False)
        os._exit(0)                # ポートが閉じ、OS も両方の線を OFF にする
    signal.signal(signal.SIGTERM, quit_)
    signal.signal(signal.SIGINT, quit_)

    def key_loop():
        try:
            os.sched_setscheduler(0, os.SCHED_FIFO, os.sched_param(10))
        except (OSError, AttributeError):
            pass
        keyer.run()
    threading.Thread(target=key_loop, daemon=True).start()

    sock.settimeout(1.0)
    last_status = 0.0
    while keyer.error is None:
        if time.time() - last_status >= 3.0:
            last_status = time.time()
            write_status(True, 0, keyer.max_late_ms)
        try:
            data, addr = sock.recvfrom(16)
        except socket.timeout:
            continue
        if len(data) == 5 and data[0] == 0xE0:
            sock.sendto(b"\xE1" + data[1:5] + keyer.now_ms().to_bytes(4, "big"), addr)
        elif len(data) == 1 and data[0] == 0xFF:
            sock.sendto(b"\xFE", addr)
        elif len(data) == 10 and data[0] in (0x00, 0x01):
            keyer.add(data[0] == 0x01, int.from_bytes(data[2:10], "big"))
    keyer.stop()
    write_status(False)
    sys.exit(1)

# ─────────────────────────────────────────────────────────────────────────────
# エントリーポイント
# ─────────────────────────────────────────────────────────────────────────────
def main():
    parser = argparse.ArgumentParser(description="RemoteKeyer CW ブリッジ")
    parser.add_argument("--mode", choices=["serial", "ncm", "keying"], default=None,
                        help="動作モード: serial (デフォルト) / ncm")
    parser.add_argument("--line", choices=["rts", "dtr"], default="rts", help="keying モードで使う信号線")
    parser.add_argument("arg", nargs="?", default=None,
                        help="シリアルモード: デバイスパス (/dev/ttyUSBx)\n"
                             "NCM モード: Server NCM IP (省略時: 192.168.7.1)")
    args = parser.parse_args()

    # モード自動判定: 引数が /dev/ で始まればシリアル, それ以外は NCM
    if args.mode is None:
        if args.arg and args.arg.startswith("/dev/"):
            args.mode = "serial"
        else:
            args.mode = "ncm"

    if args.mode == "keying":
        if not args.arg:
            parser.error("keying モードにはデバイスパスが必要です")
        run_keying(args.arg, args.line)
    elif args.mode == "ncm":
        server_ip = args.arg if args.arg and not args.arg.startswith("/dev/") else "192.168.7.1"
        run_ncm(server_ip)
    else:
        dev = args.arg or "/dev/ttyUSB0"
        run_serial(dev)

if __name__ == "__main__":
    main()
