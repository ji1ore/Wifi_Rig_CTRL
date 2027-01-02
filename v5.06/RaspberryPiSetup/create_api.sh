#!/bin/bash
# v4.21: 表示言語 (アプリが WRC_LANG=en を渡すと英語。未指定は日本語)
case "${WRC_LANG:-ja}" in en*) _WRC_EN=1 ;; *) _WRC_EN=0 ;; esac
_m() { if [ "$_WRC_EN" = 1 ]; then echo "$2"; else echo "$1"; fi; }
_t() { if [ "$_WRC_EN" = 1 ]; then printf '%s' "$2"; else printf '%s' "$1"; fi; }
# api.py を完全に再作成する
# set -e は使わない — sudo が不要なステップが sudo 失敗で止まらないよう
ME=${SUDO_USER:-$(whoami)}
# root として sudo なしで実行された場合 (api.py から呼ばれる場合など)、
# fastapi ディレクトリを持つ実ユーザーにフォールバック
if [ "$ME" = "root" ]; then
    _FOUND=$(getent passwd | awk -F: '$3>=1000 && $3<65534 {print $1}' | while read _u; do
        _h=$(getent passwd "$_u" | cut -d: -f6)
        [ -d "$_h/fastapi" ] && echo "$_u" && break
    done)
    [ -n "$_FOUND" ] && ME="$_FOUND"
fi
ME_HOME=$(getent passwd "$ME" | cut -d: -f6)

if [ -f $ME_HOME/fastapi/api.py ]; then
    cp $ME_HOME/fastapi/api.py $ME_HOME/fastapi/api.py.bak2
    _m "バックアップ: api.py.bak2" "Backup: api.py.bak2"
fi

# sudo が使えるか確認（パスワードなしで実行できる場合のみシステム設定を行う）
_HAS_SUDO=false
if sudo -n true 2>/dev/null; then
    _HAS_SUDO=true
    _m "=== sudo 利用可能: システム設定を実施 ===" "=== sudo available: applying system settings ==="
else
    _m "=== sudo パスワードが必要なためシステム設定をスキップ ===" "=== sudo needs a password: skipping system settings ==="
    _m "=== 初回のみ SSH で実行: sudo bash $ME_HOME/create_api.sh ===" "=== First time only, run via SSH: sudo bash $ME_HOME/create_api.sh ==="
fi

# ビルド/クローンに必須の基本ツールを「最初に」確保する（git/g++/cmake/make）。
# ここは _HAS_SUDO ゲートの外に置く: Update Pi 経由では sudo フル権限(sudo -n true)が通らず
# _HAS_SUDO=false になるが、apt-get は NOPASSWD なので sudo -n apt-get で導入できる。
# 以前は git を FT8 ビルド直前に、しかも g++ が無いときだけ入れていたため、g++ はあるが git が
# 無い環境で Hamlib/Direwolf/ft8_lib の git clone が "git: command not found" で失敗していた。
for _tool in git g++ cmake make; do
    if ! command -v "$_tool" > /dev/null 2>&1; then
        _m "=== $_tool をインストール中 ===" "=== Installing $_tool ==="
        sudo -n apt-get -o DPkg::Lock::Timeout=180 install -y "$_tool" 2>/dev/null \
            && _m "$_tool インストール完了" "$_tool installed" \
            || _m "警告: $_tool 未導入（SSHで: sudo apt-get install -y $_tool）" "Warning: $_tool not installed (via SSH: sudo apt-get install -y $_tool)"
    fi
done

if $_HAS_SUDO; then
    # sox インストール (arecord|sox パイプラインで音量増幅に使用) — 依存パッケージは早めに確保
    if ! command -v sox > /dev/null 2>&1; then
        _m "=== sox をインストール中 ===" "=== Installing sox ==="
        sudo apt-get -o DPkg::Lock::Timeout=120 install -y sox && _m "sox インストール完了" "sox installed" || _m "警告: sox インストール失敗" "Warning: sox install failed"
    else
        _m "sox 既存: スキップ" "sox already installed: skipped"
    fi

    # minimodem (RTTY 送受信用, GPL-3.0) — apt から導入。api.py 側でも未導入なら自動 apt する。
    if ! command -v minimodem > /dev/null 2>&1; then
        _m "=== minimodem をインストール中 ===" "=== Installing minimodem ==="
        sudo apt-get -o DPkg::Lock::Timeout=120 install -y minimodem && _m "minimodem インストール完了" "minimodem installed" || _m "警告: minimodem インストール失敗" "Warning: minimodem install failed"
    else
        _m "minimodem 既存: スキップ" "minimodem already installed: skipped"
    fi

    # 古いセットアップで $(whoami) がリテラルのまま書かれた壊れた sudoers ファイルを削除
    if [ -f /etc/sudoers.d/fastapi ] && sudo grep -qF '$(whoami)' /etc/sudoers.d/fastapi 2>/dev/null; then
        sudo rm -f /etc/sudoers.d/fastapi
        _m "古い sudoers ファイル削除: /etc/sudoers.d/fastapi" "Removed the old sudoers file: /etc/sudoers.d/fastapi"
    fi

    # 古いセットアップで $HOME や /home/pi がリテラルのまま書かれた壊れたサービスファイルを修正
    # (Migration fix: detects old service files that hardcoded /home/pi or $HOME literally
    #  and replaces them with the current user's actual home directory. The string "/home/pi"
    #  here is a search pattern for migration, NOT a hardcoded username assumption.)
    _CURRENT_USER=$ME
    for _svc in /etc/systemd/system/fastapi.service /etc/systemd/system/fastapi-audio.service /etc/systemd/system/direwolf.service; do
        if [ -f "$_svc" ]; then
            _fixed=false
            if sudo grep -qF '$HOME' "$_svc" 2>/dev/null; then
                sudo sed -i "s|WorkingDirectory=\\\$HOME|WorkingDirectory=$ME_HOME|g; s|EnvironmentFile=-\\\$HOME|EnvironmentFile=-$ME_HOME|g; s|ExecStart=\\\$HOME|ExecStart=$ME_HOME|g; s|-c \\\$HOME/|-c $ME_HOME/|g" "$_svc"
                _fixed=true
            fi
            if sudo grep -qF '/home/pi' "$_svc" 2>/dev/null; then
                sudo sed -i "s|WorkingDirectory=/home/pi|WorkingDirectory=$ME_HOME|g; s|-c /home/pi/|-c $ME_HOME/|g; s|ExecStart=/home/pi|ExecStart=$ME_HOME|g" "$_svc"
                _fixed=true
            fi
            if sudo grep -qE 'WorkingDirectory=/root/|ExecStart=/root/|EnvironmentFile=-/root/' "$_svc" 2>/dev/null; then
                sudo sed -i "s|WorkingDirectory=/root/|WorkingDirectory=$ME_HOME/|g; s|ExecStart=/root/|ExecStart=$ME_HOME/|g; s|EnvironmentFile=-/root/|EnvironmentFile=-$ME_HOME/|g" "$_svc"
                _fixed=true
            fi
            if sudo grep -qF '%h' "$_svc" 2>/dev/null; then
                sudo sed -i "s|WorkingDirectory=%h|WorkingDirectory=$ME_HOME|g; s|EnvironmentFile=-%h|EnvironmentFile=-$ME_HOME|g; s|ExecStart=%h|ExecStart=$ME_HOME|g; s|-c %h/|-c $ME_HOME/|g" "$_svc"
                _fixed=true
            fi
            if sudo grep -qE '^User=(pi|root)$|^Group=(pi|root)$' "$_svc" 2>/dev/null; then
                sudo sed -i "s|^User=pi$|User=$_CURRENT_USER|g; s|^User=root$|User=$_CURRENT_USER|g; s|^Group=pi$|Group=$_CURRENT_USER|g; s|^Group=root$|Group=$_CURRENT_USER|g" "$_svc"
                _fixed=true
            fi
            $_fixed && _m "サービスファイル修正: $_svc" "Service file fixed: $_svc"
        fi
    done

    # 実行ユーザーが sudo なしで systemctl restart できるよう NOPASSWD 設定
    echo "$ME ALL=(ALL) NOPASSWD: /bin/systemctl restart fastapi, /bin/systemctl restart fastapi-audio, /bin/systemctl restart direwolf, /bin/systemctl start direwolf, /bin/systemctl stop direwolf, /bin/systemctl reboot, /bin/chown $ME\:$ME $ME_HOME/fastapi/api.py, /usr/bin/chown $ME\:$ME $ME_HOME/fastapi/api.py, /usr/bin/apt-get *, /usr/bin/make install, /usr/local/bin/make install, /sbin/ldconfig, /usr/sbin/ldconfig, /usr/bin/nmcli *, /usr/bin/python3 /tmp/*.py, /usr/bin/python3 *.py, /bin/python3 /tmp/*.py" \
        | sudo tee /etc/sudoers.d/fastapi-restart > /dev/null
    sudo chmod 0440 /etc/sudoers.d/fastapi-restart
    _m "NOPASSWD 設定完了" "NOPASSWD configured"

    # fastapi.service に EnvironmentFile + Restart=always を追加
    sudo mkdir -p /etc/systemd/system/fastapi.service.d/
    cat << ENVEOF | sudo tee /etc/systemd/system/fastapi.service.d/env.conf
[Service]
User=$ME
EnvironmentFile=-$ME_HOME/fastapi/.env
Restart=always
RestartSec=3
ENVEOF
    sudo mkdir -p /etc/systemd/system/fastapi-audio.service.d/
    cat << ENVEOF2 | sudo tee /etc/systemd/system/fastapi-audio.service.d/env.conf
[Service]
EnvironmentFile=-$ME_HOME/fastapi/.env
Restart=always
RestartSec=3
ENVEOF2

    # direwolf.service が SIGKILL 後に再起動しないよう drop-in を追加
    sudo mkdir -p /etc/systemd/system/direwolf.service.d/
    cat << 'DROPINEOF' | sudo tee /etc/systemd/system/direwolf.service.d/no-kill-restart.conf
[Service]
RestartPreventExitStatus=SIGKILL
DROPINEOF
    sudo systemctl daemon-reload
    _m "drop-in 設定完了" "drop-in configured"

fi

# .env ファイルが未作成なら空テンプレートを生成
if [ ! -f $ME_HOME/fastapi/.env ]; then
    echo "# API Key 認証。キーを設定する場合は下の行を編集して有効にする" > $ME_HOME/fastapi/.env
    echo "# API_KEY=your_secret_key_here" >> $ME_HOME/fastapi/.env
    _m ".env テンプレート生成: $ME_HOME/fastapi/.env" ".env template created: $ME_HOME/fastapi/.env"
fi

# USB オーディオデバイスを毎回自動検出して .env に反映
# （Pi 更新後のデバイス名変化に追従するため、既存設定も上書きする）
# mawk 対応: 3引数 match() を使わず sub() で抽出
_auto_card=$(arecord -l 2>/dev/null | awk '/USB Audio/{
    sub(/.*card [0-9]+: /, ""); sub(/[ \[,].*/, ""); print; exit
}')
if [ -n "$_auto_card" ]; then
    _auto_dev="plughw:CARD=${_auto_card},DEV=0"
    grep -v "^ALSA_CAPTURE=\|^ALSA_PLAYBACK=" $ME_HOME/fastapi/.env > /tmp/_env_tmp 2>/dev/null \
        && mv /tmp/_env_tmp $ME_HOME/fastapi/.env
    echo "ALSA_CAPTURE=$_auto_dev" >> $ME_HOME/fastapi/.env
    echo "ALSA_PLAYBACK=$_auto_dev" >> $ME_HOME/fastapi/.env
    _m "ALSA デバイス自動検出・更新: $_auto_dev → .env を更新" "ALSA device detected: $_auto_dev → .env updated"
else
    _m "警告: USB オーディオデバイスが未検出 — ALSA_CAPTURE は現在の設定のまま" "Warning: no USB audio device found — ALSA_CAPTURE left as is"
fi

# Wi-Fi パワーセーブ恒久無効化（受信音の定期的な音切れ対策。setup_fastapi_radio.sh と同じ処理を
# Update Pi 経路でも適用する — Update Pi は create_api.sh を実行するため、ここに無いと初回セットアップ
# 以外の経路で省電力が有効のまま残り音切れが再発する）。SSH は Wi-Fi 経由のため NM restart はしない。
if command -v nmcli >/dev/null 2>&1; then
    sudo mkdir -p /etc/NetworkManager/conf.d
    printf '[connection]\nwifi.powersave = 2\n' | sudo tee /etc/NetworkManager/conf.d/wifi-powersave-off.conf >/dev/null
    _m "Wi-Fi パワーセーブ恒久無効化 (NetworkManager wifi.powersave=2, 再起動後有効)" "Wi-Fi power save permanently disabled (NetworkManager wifi.powersave=2, effective after reboot)"
fi
for _wif in wlan0 wlan1; do sudo iw dev "$_wif" set power_save off 2>/dev/null && echo "iw $_wif power_save off" || true; done

# Wi-Fi 見張り(wifi-watchdog)の更新 (v5.06)。以前の版は ping が1回返らないだけで使用中の Wi-Fi をつなぎ直し、
# 受信音が約7秒途切れていた。導入済みの Pi だけ、中身が古ければ置き換える(無い Pi には入れない)。
# 本文は setup_fastapi_radio.sh と同じにしておくこと。Update Pi 経由では sudo が限られるため、許可済みの python3 /tmp/*.py で行う。
if [ -f /usr/local/bin/wifi-watchdog.sh ]; then
    _wd_new=$(mktemp /tmp/wrc_wd_XXXXXX); _wd_py=$(mktemp /tmp/wrc_wd_XXXXXX.py)
    cat > "$_wd_new" <<'WDEOF'
#!/bin/bash
# wlan0 の見張り。ルーター(ゲートウェイ)に届かない状態が続いた時だけ、つなぎ直す。
# v5.06: 以前は ping が1回返らないだけで、使用中の Wi-Fi を切ってつなぎ直していた(受信音が約7秒途切れる)。
#        約5秒おきに3回確かめ、1回でも応答があれば何もしない。ping に答えないルーターは ARP の応答で判断する。
IFACE=wlan0
fails=0
gateway() { ip -4 route show default dev "$IFACE" 2>/dev/null | awk '/default/{print $3; exit}'; }
alive() {
    [ -n "$1" ] || return 1
    ping -c3 -i0.5 -W2 "$1" >/dev/null 2>&1 && return 0
    ip -4 neigh show "$1" dev "$IFACE" 2>/dev/null | grep -q REACHABLE
}
check() {
    local n
    for n in 1 2 3; do
        [ "$n" -gt 1 ] && sleep 5
        gw="$(gateway)"
        if alive "$gw"; then
            [ "$n" -gt 1 ] && logger -t wifi-watchdog "gateway missed $((n-1)) check(s), link is up: no action"
            return 0
        fi
    done
    return 1
}
while true; do
    if check; then
        fails=0
        iw dev "$IFACE" set power_save off 2>/dev/null || true
    else
        fails=$((fails+1))
        logger -t wifi-watchdog "link down (gw=${gw:-none}) attempt=$fails"
        nmcli device connect "$IFACE" >/dev/null 2>&1 \
            || { nmcli networking off >/dev/null 2>&1; sleep 2; nmcli networking on >/dev/null 2>&1; }
        if [ "$fails" -ge 4 ]; then
            logger -t wifi-watchdog "reloading brcmfmac driver"
            modprobe -r brcmfmac 2>/dev/null; sleep 3; modprobe brcmfmac 2>/dev/null; sleep 5
            nmcli device connect "$IFACE" >/dev/null 2>&1 || true
            fails=0
        fi
    fi
    sleep 20
done
WDEOF
    if cmp -s "$_wd_new" /usr/local/bin/wifi-watchdog.sh; then
        _m "Wi-Fi 見張り: 更新済み" "Wi-Fi watchdog: already up to date"
    else
        cat > "$_wd_py" <<'WDPYEOF'
import os, subprocess, sys
dst = "/usr/local/bin/wifi-watchdog.sh"
with open(sys.argv[1]) as f:
    body = f.read()
with open(dst + ".new", "w") as f:
    f.write(body)
os.chmod(dst + ".new", 0o755)
os.replace(dst + ".new", dst)
subprocess.run(["systemctl", "restart", "wifi-watchdog.service"], check=True)
WDPYEOF
        if sudo -n /usr/bin/python3 "$_wd_py" "$_wd_new" 2>/dev/null; then
            _m "Wi-Fi 見張りを更新しました（受信音が数秒途切れる問題の修正）" "Wi-Fi watchdog updated (fixes receive audio dropping for several seconds)"
        else
            _m "警告: Wi-Fi 見張りを更新できません（SSHで: sudo bash $ME_HOME/create_api.sh）" "Warning: could not update the Wi-Fi watchdog (via SSH: sudo bash $ME_HOME/create_api.sh)"
        fi
    fi
    rm -f "$_wd_new" "$_wd_py"
fi

cat > $ME_HOME/fastapi/api.py <<'APIEOF'
from contextlib import asynccontextmanager
from fastapi import FastAPI, BackgroundTasks, Depends, HTTPException, Request, Security, Form, Query
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import StreamingResponse, PlainTextResponse
from fastapi.security import APIKeyHeader
from fastapi.staticfiles import StaticFiles
from starlette.background import BackgroundTask
from pydantic import BaseModel
import array
import glob
import os
from pathlib import Path
import queue as _queue
import select
import signal
import socket
import struct
import subprocess
import threading
import time
import asyncio
import hmac
import re
import datetime
try:
    import serial as _serial
    _HAS_SERIAL = True
except ImportError:
    _HAS_SERIAL = False

# API Key 認証（環境変数 API_KEY が設定されている場合のみ有効）
API_KEY = os.environ.get("API_KEY", "")
API_VERSION = "5.06"

# ALSAデバイス設定 (環境変数 or POST /radio/audio_device で変更可)
_alsa_capture_dev  = os.environ.get("ALSA_CAPTURE",  "plughw:CARD=CODEC,DEV=0")
_alsa_playback_dev = os.environ.get("ALSA_PLAYBACK", "plughw:CARD=CODEC,DEV=0")

def _alsa_card_name(dev: str) -> str:
    import re
    m = re.search(r'CARD=([^,]+)', dev)
    return m.group(1) if m else ""

def _alsa_init_volume():
    card = _alsa_card_name(_alsa_playback_dev)
    if not card:
        return
    for ctrl in ["PCM", "Speaker", "Headphone", "Master"]:
        r = subprocess.run(["amixer", "-c", card, "sset", ctrl, "100%"],
                           capture_output=True)
        if r.returncode == 0:
            print(f"[alsa_init] {card} '{ctrl}' set to 100%")
            break

_alsa_init_volume()
_api_key_header = APIKeyHeader(name="X-API-Key", auto_error=False)

async def verify_key(key: str = Security(_api_key_header), api_key: str = Query(default=None)):
    actual = key or api_key or ""
    if API_KEY and not hmac.compare_digest(actual, API_KEY):
        raise HTTPException(status_code=403, detail="Forbidden")

import logging as _logging

class _SuppressConnErrors(_logging.Filter):
    _SKIP = ("Broken pipe", "Connection reset", "EPIPE", "ConnectionResetError")
    def filter(self, record):
        msg = record.getMessage()
        return not any(s in msg for s in self._SKIP)

_logging.getLogger("uvicorn.error").addFilter(_SuppressConnErrors())

@asynccontextmanager
async def lifespan(app: FastAPI):
    # v4.21: 同期エンドポイント/同期ジェネレータ用スレッドプールの上限(既定 40)を引き上げる。
    #   音声・RTTY のストリームが 1 本ずつワーカーを占有するため、既定値では /rigs 等の
    #   単発 API が巻き添えでタイムアウトしやすかった。根本対策(_FfmpegMgr のロック修正)と併用。
    try:
        import anyio
        anyio.to_thread.current_default_thread_limiter().total_tokens = 100
        print("[lifespan] thread pool limit -> 100", flush=True)
    except Exception as e:
        print(f"[lifespan] thread pool limit not changed: {e}", flush=True)
    threading.Thread(target=watchdog_heartbeat, daemon=True).start()
    threading.Thread(target=_ensure_venv_numpy, daemon=True).start()
    threading.Thread(target=_ensure_minimodem, daemon=True).start()
    threading.Thread(target=_ensure_sstv, daemon=True).start()
    threading.Thread(target=_mod_loop, daemon=True).start()   # v5.01: 変調入力の自動切替
    yield

# v4.21: アプリの表示言語(X-App-Lang: ja/en、または ?lang=)。Pi からアプリへ送る文言をこれに合わせる。
# 古いアプリはヘッダーを送らないので既定は日本語のまま。
_ui_lang = "ja"

async def _capture_lang(request: Request):
    global _ui_lang
    v = (request.headers.get("X-App-Lang") or request.query_params.get("lang") or "").strip().lower()
    if v.startswith("en"):
        _ui_lang = "en"
    elif v.startswith("ja"):
        _ui_lang = "ja"

# v5.01: 変調入力の自動切替(_mod_loop)のために「アプリ等の通信があった時刻」を記録する。
async def _mod_mark_client(request: Request):
    """verify_key を通ったリクエストだけをクライアントの通信とみなす。"""
    request.scope["mod_client"] = True
    _mod_touch()


class _ModActivityMiddleware:
    """音声などの長いストリームの間も、データが流れるたびに通信ありとして記録する。"""
    def __init__(self, app):
        self.app = app

    async def __call__(self, scope, receive, send):
        if scope["type"] != "http":
            return await self.app(scope, receive, send)

        async def _recv():
            m = await receive()
            if scope.get("mod_client") and m["type"] == "http.request":
                _mod_touch()
            return m

        async def _send(m):
            await send(m)
            if scope.get("mod_client"):
                _mod_touch()

        await self.app(scope, _recv, _send)


def T(ja: str, en: str) -> str:
    """アプリの表示言語に合わせて日本語/英語の文言を返す(v4.21)。"""
    return en if _ui_lang == "en" else ja

app = FastAPI(dependencies=[Depends(verify_key), Depends(_capture_lang), Depends(_mod_mark_client)], lifespan=lifespan)
app.add_middleware(_ModActivityMiddleware)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

# 動的パス（ユーザー名に依存しない）
_HOME_DIR = Path(__file__).resolve().parent.parent  # /home/<user>
_FASTAPI_DIR = Path(__file__).resolve().parent       # /home/<user>/fastapi
_VENV_PY = str(_FASTAPI_DIR / "bin" / "python3")
_CW_BRIDGE_PY = str(_HOME_DIR / "cw_bridge.py")

# ─── FT8 サーバーサイドデコード ────────────────────────────────────────────
import wave
import tempfile
import json as _json

_ft8_rx_clients: list = []
_ft8_rx_clients_lock = threading.Lock()
# v4.12: スマホ回線(VPN/セルラー)の瞬断・遅延でSSEが切れても、この秒数はPi側の判断で
# AUTO/QSO/CQ AUTOの送信を続ける(FT8で4ピリオド)。過ぎたら従来どおり安全のため送信停止。
_FT8_CLIENT_GRACE_S: float = 60.0
# v4.12: 送信開始後に直前ピリオドの復号が終わり QSO が次ステップへ進んだ場合、送信中の
# 古いメッセージを止めて新しいメッセージで出し直す(PTTはONのまま)。この秒数(スロット頭から)
# までなら出し直す。遅れはそのまま相手側のDTになる(FT8は+2.5s程度まで復号可能)。
# v5.04: 2.5→4.0。約2.1秒より遅れた分は _fit_slot が信号の頭を削るので、相手側の DT はそれ以上大きくならない
#   (4.0秒なら頭の約15%を失う)。古い文を1周期送るより、欠けても次の文を送る方が交信が進む。
_FT8_LATE_RESTART_S: float = 4.0
_RR73_MAX_UNANSWERED: int = 3   # v5.04: 相手から何も来ないまま RR73 をこの回数送ったら、交信成立として終える
_rr73_run: dict = {"msg": "", "n": 0}
# v4.12: 2段デコードで「早期復号が相手の返信を処理したピリオド」の開始エポック。
# 早期は録音先頭13.5秒しか見ない(取込遅延で信号末尾が切れることがある)ため、早期で
# 返信を拾えなかったピリオドはフル復号で QSO SM を実行する(フォールバック)。
_qso_sm_done_epoch: float = -1.0
_cq_last_done: dict = {"dx": "", "t": 0.0}   # v4.21: 直前に完了した QSO 相手(CQ AUTO の誤再開防止)
_FT4_LATE_RESTART_S: float = 1.0
_ft8_clients_gone_at: float = 0.0   # 最後のSSEクライアントが切れた時刻(0=接続中/未接続)
_ft8_decode_running  = False
_ft8_decode_thread: threading.Thread | None = None
_jt9_decode_done = threading.Event()
_jt9_decode_done.set()  # 初期値: jt9未実行 = "完了" 状態
_ft8_early_done = threading.Event()   # v5.04: 2段デコードの早期復号が済んだか(返事を処理した時点で済みとする)
_ft8_early_done.set()
_qso_sm_lock = threading.Lock()       # v5.04: 早期とフルの復号が同じ返事を同時に処理しないように
_mfsk_binary_warning_sent = False  # system_msg を1回だけ送る

FT8_SAMPLE_RATE = 12000
FT8_PERIOD_S    = 15.0
FT8_BYTES       = int(FT8_SAMPLE_RATE * FT8_PERIOD_S) * 2  # 360000

_MFSK_DECODE_BIN = os.environ.get(
    "MFSK_DECODE_BIN",
    os.path.expanduser("~/mfsk-decode/target/release/mfsk-decode")
)
_ft8_last_decode_info: dict = {"stdout": "", "stderr": "", "decoded": 0, "period": -1}
_ft8_decode_depth: int = 1  # 1=fast(sync>=3.0,75cand) 2=normal(sync>=1.0,200cand) 3=deep(sync>=0.5,300cand)
_ft8_decode_filter: list = []  # [(center_hz, range_hz), ...], empty = no filter
_ft8_is_ft4: bool = False   # True=FT4 mode (7.5s period), False=FT8 (15s period)
# 2段デコード: 多局/高depthで前周期の復号が次TX境界までに終わらず返信が1サイクル遅れる対策。
# ON時、各RX周期で (1)早期=周期末より手前で打ち切った音声を depth1・表示なしで復号しQSO SMで
# 返信を前倒し確定、(2)フル=フル長・選択depth・表示のみ(QSO SMなし) の2本を走らせる。
# 表示用はフル長のため、表示される信号数は減らない。OFF=従来(フル1本・QSO SMあり)。
_ft8_two_stage: bool = False
_FT8_EARLY_TAIL_S: float = 0.7  # FT8(15s周期)で早期復号用に末尾からスキップする秒(後方ガード)
# v4.12: 1.5→0.7。取込(arecord|sox)遅延で録音先頭13.5秒だと相手信号の末尾(13.14s)が切れ、
#   早期復号が返信を取りこぼしていた。信号末尾まで入るよう遅らせる(depth1は0.1〜0.2秒で終わる)。
_FT4_EARLY_TAIL_S: float = 0.8  # FT4(7.5s周期)用
_ALL_TXT_PATH: str = os.path.expanduser("~/ALL.TXT")

# ─── AutoTX state ───────────────────────────────────────────────────────────
_auto_tx: dict = {
    "active": False,
    "mode": "even",   # "even"=period 0,2 (UTC 0s/30s)  /  "odd"=period 1,3 (15s/45s)
    "msg": "",
    "audio_freq": 1500,
}

# ─── CQ AUTO mode ────────────────────────────────────────────────────────────
_cq_auto: dict = {
    "active": False,
    "msg": "",         # CQ message (e.g. "CQ JH1XYZ PM95")
    "mode": "even",
    "audio_freq": 1500,
    "my_call": "",
    "my_grid": "",
}

# ─── QSO sequence state machine ─────────────────────────────────────────────
# state: 0=send_first 1=wait_report 2=send_rr73 3=wait_73 4=done
_qso: dict = {
    "active": False,
    "dx_call": "",
    "my_call": "",
    "state": 0,
    # state 0=send_step1  1=wait_reply1
    # state 2=send_step2  3=wait_reply2
    # state 4=send_step3  5=wait_step4  6=done
    "tx_mode": "odd",
    "audio_freq": 1500,
    "next_msg": "",
    "step1_msg":   "",    # DX MY GRID
    "step_snr_msg":"",   # DX MY NN   (Rなし SNR。DX指定でstep1→step2として使用、空なら省略)
    "step2_msg":   "",   # DX MY R-NN (空なら skip して step3 へ)
    "step3_msg":   "",   # DX MY RR73
    "step4_msg":   "",   # DX MY 73   (空なら step3 後に done)
    "snr_rcvd": "",      # DX からの SNR レポート
    "snr_sent": "",      # こちらから送った SNR レポート
    "snr_dx_peak": None, # QSO 中に受信した DX の最強 SNR (int)
    "cq_sender": False,  # True=CQ発信側（step2はSNRのみ）、False=DX指定呼び出し側（R-SNR）
}


_ft8_known_calls: set = set()  # セッション中に確認されたコールサイン
_ft8_my_call: str = ""        # 最後に設定された自局コールサイン（QSO外でも参照用）
_last_compound_dx: str = ""   # 最後にデコードされた複合コールサイン（/付き）


def _all_txt_line(epoch: float, tx: bool, snr: int, dt: float, freq: int, msg: str) -> str:
    """v4.50: ALL.TXT の1行。WSJT-X と同じ並び(ダイヤル周波数MHz入り)で、送信(Tx)も残す。"""
    ts   = datetime.datetime.utcfromtimestamp(epoch).strftime("%y%m%d_%H%M%S")
    mode = "FT4" if _ft8_is_ft4 else "FT8"
    try:
        dial = int(radio_cache.get("freq", 0) or 0) / 1e6
    except Exception:
        dial = 0.0
    return f"{ts} {dial:9.3f} {'Tx' if tx else 'Rx'} {mode}  {snr:+4d}  {dt:+5.1f}  {freq:4d}  {msg}\n"


def _is_unknown_hash(tok: str) -> bool:
    """<...> <......> など jt9 の未解決ハッシュトークンを判定（ドット数不問）"""
    return (len(tok) >= 4 and tok[0] == '<' and tok[-1] == '>'
            and len(tok[1:-1]) > 0 and all(c in '.?' for c in tok[1:-1]))


def _resolve_unknown_hashes(msgs: list) -> list:
    """jt9 が解決できなかった <...> をQSOコンテキストの既知コールサインで置換。
    Type 4 メッセージで複合コールサインと組み合わさると my_call も <...> になるため。"""
    global _ft8_known_calls, _last_compound_dx

    # 今期のデコード済みコールサインをセッションキャッシュに追加
    for m in msgs:
        for tok in m["msg"].split():
            clean = tok.strip("<>")
            if clean and clean != "..." and not all(c in ".?" for c in clean):
                clean_upper = clean.upper()
                _ft8_known_calls.add(clean_upper)
                # 複合コールサイン（/付き）は最後にデコードされたものを記録
                if "/" in clean_upper:
                    _last_compound_dx = clean_upper

    qso_active = _qso.get("active", False)
    qso_dx = _qso.get("dx_call", "").upper()
    qso_my = _qso.get("my_call", "").upper() or _ft8_my_call.upper()

    # QSO外でも my_call が既知なら、複合コールサイン候補（/を含む）を探す
    compound_candidates = sorted(
        {c for c in _ft8_known_calls if "/" in c}, key=len
    ) if not qso_active else []

    result = []
    for m in msgs:
        parts = m["msg"].split()
        if len(parts) >= 2:
            p0 = parts[0].strip("<>").upper()
            p1 = parts[1].strip("<>").upper()
            uh0 = _is_unknown_hash(parts[0])
            uh1 = _is_unknown_hash(parts[1])
            if uh0 or uh1:
                print(f"[hash_resolve] msg={m['msg']!r} qso_active={qso_active} qso_dx={qso_dx!r} qso_my={qso_my!r} uh0={uh0} uh1={uh1} compound_cands={compound_candidates}")
            if qso_active:
                # position 0 が DX、position 1 が <...> → my_call で置換
                if qso_dx and qso_my and p0 == qso_dx and uh1:
                    m = dict(m); parts[1] = qso_my; m["msg"] = " ".join(parts)
                # position 0 が my_call、position 1 が <...> → dx_call で置換
                elif qso_my and qso_dx and p0 == qso_my and uh1:
                    m = dict(m); parts[1] = qso_dx; m["msg"] = " ".join(parts)
                # position 0 が <...>、position 1 が DX → my_call で置換
                elif qso_dx and qso_my and uh0 and p1 == qso_dx:
                    m = dict(m); parts[0] = qso_my; m["msg"] = " ".join(parts)
                # position 0 が <...>、position 1 が my_call → dx_call で置換
                elif qso_my and qso_dx and uh0 and p1 == qso_my:
                    m = dict(m); parts[0] = qso_dx; m["msg"] = " ".join(parts)
            elif qso_my and uh0 and p1 == qso_my and len(compound_candidates) == 1:
                # QSO外: position 0 が <...>、position 1 が my_call、複合候補が1局のみ
                m = dict(m); parts[0] = compound_candidates[0]; m["msg"] = " ".join(parts)
        result.append(m)
    return result


def _ft8_broadcast(data: dict):
    msg = ("data: " + _json.dumps(data, ensure_ascii=False) + "\n\n").encode()
    with _ft8_rx_clients_lock:
        for q in list(_ft8_rx_clients):
            if q.full():
                try: q.get_nowait()
                except _queue.Empty: pass
            try: q.put_nowait(msg)
            except _queue.Full: pass


def _parse_jt9_output(stdout: str) -> list:
    """jt9 出力をパース。フォーマットはバージョンにより異なる。
    確認済みフォーマット例:
      UTC SNR  DT   FREQ [~] MESSAGE  (Raspberry Pi OS wsjtx)
      UTC  DT FREQ  SNR  [~] MESSAGE  (WSJT-X 標準)
    戦略:
      1. FREQ を先に特定 (整数 100–4000) — SNR 範囲と重複しない
      2. FREQ より前の整数から SNR を取得 (FREQ 前にあれば)
      3. なければ FREQ 直後の整数を SNR として取得 (標準フォーマット)
      4. メッセージは FREQ (+ SNR があれば) の後ろ、旗文字を除外
    """
    msgs = []
    for line in stdout.splitlines():
        parts = line.strip().split()
        if len(parts) < 4:
            continue
        try:
            # Step 1: FREQ を探す (index 1 以降の最初の整数 100–4000)
            freq_idx = -1
            for i in range(1, len(parts)):
                try:
                    iv = int(parts[i])
                    if 100 <= iv <= 4000:
                        freq_idx = i
                        break
                except ValueError:
                    pass
            if freq_idx < 0:
                continue
            freq = int(parts[freq_idx])

            # Step 2: SNR を探す (FREQ より前の整数 -40–+30)
            snr = None
            for i in range(1, freq_idx):
                try:
                    iv = int(parts[i])
                    if -40 <= iv <= 30:
                        snr = iv
                        break
                except ValueError:
                    pass

            # Step 3: FREQ 直後に SNR がある場合 (標準フォーマット)
            msg_start = freq_idx + 1
            if snr is None and msg_start < len(parts):
                try:
                    iv = int(parts[msg_start])
                    if -40 <= iv <= 30:
                        snr = iv
                        msg_start += 1
                except ValueError:
                    pass

            if snr is None:
                continue

            # Step 4: syncスコア (1桁整数) と旗文字 (~, ?, *) をスキップ
            # jt9 出力: "... FREQ  0 ~ MESSAGE" のように syncスコアが ~ の前に来ることがある
            while msg_start < len(parts):
                tok = parts[msg_start]
                if tok in ("~", "?", "*", "OOO"):
                    msg_start += 1
                elif len(tok) == 1 and tok.isdigit():
                    msg_start += 1  # sync score (0-9)
                else:
                    break
            msg = " ".join(parts[msg_start:])
            # jt9 によっては2デコード結果を ";" でつなげて1行出力するため分割
            for sub in msg.split(";"):
                sub = sub.strip()
                if sub:
                    msgs.append({"dt": 0.0, "freq": freq, "snr": snr, "msg": sub})
        except (ValueError, IndexError):
            continue
    return msgs


def _bandpass_wav(src: str, dst: str, flow: int, fhigh: int) -> bool:
    """WAV にバンドパスフィルタを適用して dst に書き込む。sox → numpy の順で試みる。"""
    # --- 方法1: sox (推奨、Pi に標準インストールされていることが多い) ---
    try:
        r = subprocess.run(
            ["sox", src, dst, "sinc", f"{flow}-{fhigh}"],
            capture_output=True, timeout=10.0
        )
        if r.returncode == 0 and os.path.exists(dst):
            return True
    except Exception:
        pass

    # --- 方法2: numpy FFT ---
    try:
        import numpy as np
        with wave.open(src, "rb") as wf:
            nch  = wf.getnchannels()
            rate = wf.getframerate()
            raw  = wf.readframes(wf.getnframes())
        data = np.frombuffer(raw, dtype=np.int16).astype(np.float32)
        if nch > 1:
            data = data[::nch]
        N    = len(data)
        fft  = np.fft.rfft(data)
        bins = np.fft.rfftfreq(N, d=1.0 / rate)
        fft[(bins < flow) | (bins > fhigh)] = 0
        out  = np.clip(np.fft.irfft(fft, n=N), -32767, 32767).astype(np.int16)
        with wave.open(dst, "wb") as wf:
            wf.setnchannels(1)
            wf.setsampwidth(2)
            wf.setframerate(rate)
            wf.writeframes(out.tobytes())
        return True
    except Exception as e:
        print(f"[bandpass] numpy failed: {e}")
        return False


def _ft8_pcm_to_wav(pcm_raw: bytes) -> str:
    """12kHz mono s16 PCM をピーク正規化して一時WAVに書き出し、パスを返す（呼び出し側/worker が削除）。"""
    try:
        import numpy as _np
        _smp = _np.frombuffer(pcm_raw, dtype=_np.int16).astype(_np.float32)
        _peak = float(_np.max(_np.abs(_smp))) if _smp.size else 0.0
        if _peak > 16384.0:
            _smp = _smp * (16384.0 / _peak)
        pcm_write = _np.clip(_smp, -32768, 32767).astype(_np.int16).tobytes()
    except Exception:
        pcm_write = pcm_raw
    fd, wav_path = tempfile.mkstemp(suffix=".wav")
    os.close(fd)
    with wave.open(wav_path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(FT8_SAMPLE_RATE)
        wf.writeframes(pcm_write)
    return wav_path


class _PskReporter:
    """PSKReporter へ受信スポット(デコードした相手局)を IPFIX/UDP で送る(オプトイン)。
    report.pskreporter.info:4739。5分に1回・固定送信元ポート。テンプレートは起動時3回＋毎時。"""
    ENT = 30351
    def __init__(self):
        self.enabled = False; self.call = ""; self.grid = ""; self.software = "WifiRigCTRL"
        self.spots = []; self.lock = threading.Lock()
        self.sock = None; self.seq = 0
        self.rid = int.from_bytes(os.urandom(4), "big")
        self.tmpl_sent = 0; self.last_tmpl = 0.0; self.last_send = 0.0; self.thread = None

    def configure(self, enabled, call, grid):
        with self.lock:
            self.call = (call or "").upper().strip()
            self.grid = (grid or "").upper().strip()
            self.enabled = bool(enabled) and bool(self.call)
        if self.enabled and self.thread is None:
            self.thread = threading.Thread(target=self._loop, daemon=True); self.thread.start()

    def add_spot(self, call, grid, freq_hz, snr, mode, t):
        if not self.enabled or not call: return
        with self.lock:
            if len(self.spots) < 300:
                self.spots.append((call.upper(), (grid or "").upper(), int(freq_hz), int(snr), mode, int(t)))

    def _loop(self):
        while True:
            time.sleep(60)
            try:
                if self.enabled: self._maybe_send()
            except Exception as e:
                print(f"[pskr] loop err {e!r}")

    @staticmethod
    def _vstr(s):
        b = s.encode("utf-8")[:254]; return bytes([len(b)]) + b
    @staticmethod
    def _set(set_id, rec):
        pad = (-len(rec)) % 4; rec = rec + b"\x00" * pad
        return struct.pack(">HH", set_id, 4 + len(rec)) + rec

    def _templates(self):
        def ef(fid, length): return struct.pack(">HHI", fid | 0x8000, length, self.ENT)
        rx = struct.pack(">HH", 0x9992, 3) + ef(2, 0xFFFF) + ef(4, 0xFFFF) + ef(8, 0xFFFF)
        sx = (struct.pack(">HH", 0x9993, 7) + ef(1, 0xFFFF) + ef(5, 4) + ef(6, 1)
              + ef(10, 0xFFFF) + ef(3, 0xFFFF) + ef(11, 1) + struct.pack(">HH", 150, 4))
        return self._set(2, rx + sx)

    def _maybe_send(self):
        now = time.time()
        with self.lock:
            if not self.spots or (now - self.last_send) < 300: return
            spots = self.spots; self.spots = []
            send_tmpl = self.tmpl_sent < 3 or (now - self.last_tmpl > 3600)
            rxset = self._set(0x9992, self._vstr(self.call) + self._vstr(self.grid) + self._vstr(self.software))
            sdata = b""
            for (call, grid, freq, snr, mode, t) in spots:
                sdata += (self._vstr(call) + struct.pack(">I", freq & 0xFFFFFFFF)
                          + struct.pack(">b", max(-128, min(127, snr))) + self._vstr(mode)
                          + self._vstr(grid) + bytes([1]) + struct.pack(">I", t))
            sset = self._set(0x9993, sdata)
            body = (self._templates() if send_tmpl else b"") + rxset + sset
            self.seq += len(spots)
            hdr = struct.pack(">HHIII", 0x000A, 16 + len(body), int(now), self.seq & 0xFFFFFFFF, self.rid)
            pkt = hdr + body
        try:
            if self.sock is None:
                self.sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); self.sock.bind(("", 0))
            self.sock.sendto(pkt, ("report.pskreporter.info", 4739))
            with self.lock:
                self.last_send = now
                if send_tmpl: self.tmpl_sent += 1; self.last_tmpl = now
            print(f"[pskr] sent {len(spots)} spots ({len(pkt)}B)")
        except Exception as e:
            print(f"[pskr] send err {e!r}")

_pskr = _PskReporter()

def _pskr_extract(msg: str):
    """FT8メッセージから送信局(DE局)コールとグリッドを推定。(call, grid) or (None, None)。"""
    toks = msg.strip().split()
    if not toks: return (None, None)
    def is_grid(s): return len(s) == 4 and s[0:2].isalpha() and s[2:4].isdigit()
    def is_call(s): return 3 <= len(s) <= 12 and any(c.isdigit() for c in s) and any(c.isalpha() for c in s)
    grid = next((t for t in toks if is_grid(t)), None)
    if toks[0] in ("CQ", "QRZ"):
        call = next((t for t in toks[1:] if is_call(t)), None)
        return (call, grid)
    if len(toks) >= 2 and is_call(toks[1]):
        return (toks[1], next((t for t in toks[2:] if is_grid(t)), None))
    return (None, None)


def _ft8_qso_advance(msgs: list, period_epoch: "float | None", is_early: bool) -> bool:
    """QSO state machine: DX 返信を検出して AUTO TX のメッセージを次ステップへ更新する。
    v5.04: 復号の途中でも呼べるように _ft8_jt9_worker から分けた。相手の返事を処理したら True。"""
    with _qso_sm_lock:
        if not _qso["active"] or not msgs:
            return False
        if period_epoch is not None and _qso_sm_done_epoch == period_epoch:
            return True      # もう一方の復号(早期/フル)が処理済み
        return _ft8_qso_advance_locked(msgs, period_epoch, is_early)


def _ft8_is_dx_reply(msg: str) -> bool:
    """交信中の相手から自局宛のメッセージか"""
    p = [t[1:-1] if t.startswith('<') and t.endswith('>') else t for t in msg.upper().split()]
    return bool(_qso.get("active")) and len(p) >= 2 and p[0] == _qso["my_call"].upper() and p[1] == _qso["dx_call"].upper()


def _ft8_qso_advance_locked(msgs: list, period_epoch: "float | None", is_early: bool) -> bool:
    global _qso_sm_done_epoch
    # FT8 message format: DESTCALL SRCCALL REPORT (first word = recipient)
    dx = _qso["dx_call"]
    me = _qso["my_call"]
    state = _qso["state"]
    # 自分宛の DX メッセージを全部取り出し、SNR 最強のものを使う
    # mfsk-core はハッシュ化コールサインを <CALL> 形式で返すため <> を除去して比較する
    def _sh(s): return s[1:-1] if s.startswith('<') and s.endswith('>') else s
    dx_msgs = [m for m in msgs
               if len(m["msg"].split()) >= 2
               and _sh(m["msg"].upper().split()[0]) == me
               and _sh(m["msg"].upper().split()[1]) == dx]
    dx_best  = max(dx_msgs, key=lambda m: m.get("snr", -99)) if dx_msgs else None
    dx_reply = dx_best["msg"].upper().split() if dx_best else None
    if dx_best is not None:
        _rr73_run["n"] = 0                      # v5.04: 相手がまだ送ってきている
    if dx_best is not None and period_epoch is not None:
        _qso_sm_done_epoch = period_epoch       # 同じピリオドの返事を2回処理しない
        if not is_early:
            print(f"[qso] reply handled by full decode (early missed): {dx_best['msg']!r}")

    # QSO 中に受信した DX の SNR を step2 メッセージに反映（改善時のみ更新）
    if dx_best is not None:
        cur_snr = dx_best.get("snr", -99)
        peak    = _qso.get("snr_dx_peak")
        if peak is None or cur_snr > peak:
            _qso["snr_dx_peak"] = cur_snr
            snr_str = f"+{cur_snr:02d}" if cur_snr >= 0 else f"{cur_snr:03d}"
            parts = _qso["step2_msg"].split()
            if len(parts) >= 3:
                # CQ発信側はRなし、DX指定呼び出し側はR付き
                parts[2] = snr_str if _qso.get("cq_sender") else f"R{snr_str}"
                _qso["step2_msg"] = " ".join(parts)
                _qso["snr_sent"]  = parts[2]
                # state 3 はすでに step2 を繰り返し送信中 → AUTO TX も即時更新してUIに通知
                if state == 3:
                    _auto_tx["msg"] = _qso["step2_msg"]
                    _ft8_broadcast({"type": "qso_state", "state": "snr_update",
                                    "msg": _qso["step2_msg"],
                                    "dx_call": dx, "my_call": me, "tx_mode": _qso["tx_mode"]})
            # step_snr_msg (Rなし SNR ステップ) も同様に更新
            snr_parts = _qso.get("step_snr_msg", "").split()
            if len(snr_parts) >= 3:
                snr_parts[2] = snr_str
                _qso["step_snr_msg"] = " ".join(snr_parts)
                if state == 2:
                    _auto_tx["msg"] = _qso["step_snr_msg"]
                    _ft8_broadcast({"type": "qso_state", "state": "snr_update",
                                    "msg": _qso["step_snr_msg"],
                                    "dx_call": dx, "my_call": me, "tx_mode": _qso["tx_mode"]})

    if state == 1 and dx_reply:
        # step1 送信後 → DX の SNR レポート受信でのみ次へ進む
        snr = dx_reply[2] if len(dx_reply) >= 3 else ""
        snr_is_report = snr.lstrip("+-").isdigit()
        if snr_is_report:
            _qso["snr_rcvd"] = snr
            # 呼びかけ側: GRID → R-SNR と交互に送信（step_snr_msg はスキップ）
            # step_snr_msg は initital_state=1 で明示的に開始した場合のみ使用
            nxt = _qso["step2_msg"] if _qso["step2_msg"] else _qso["step3_msg"]
            new_state = 3 if _qso["step2_msg"] else 5
            _qso["next_msg"] = nxt
            _qso["state"] = new_state
            _auto_tx["msg"] = nxt
            _ft8_broadcast({"type": "qso_state", "state": "got_report",
                            "msg": nxt, "snr": snr,
                            "dx_call": dx, "my_call": me, "tx_mode": _qso["tx_mode"]})
        elif snr in ("RR73", "73"):
            # DXがRR73/73を先送り（step2をスキップ）→ 73で即応答
            step4 = _qso.get("step4_msg", "")
            nxt = step4 if step4 else f"{dx} {me} 73"
            _qso["state"] = 6
            _qso["next_msg"] = nxt
            _auto_tx["msg"] = nxt
            _ft8_broadcast({"type": "qso_state", "state": "sending_73", "msg": nxt,
                            "dx_call": dx, "my_call": me,
                            "snr_rcvd": _qso.get("snr_rcvd", ""),
                            "snr_sent": _qso.get("snr_sent", "")})
        # else: グリッド等は無視 → step1 を再送し続ける
    elif state == 2 and dx_reply:
        # step_snr_msg(Rなし SNR)送信後 → DX の応答を処理
        word3 = dx_reply[2] if len(dx_reply) >= 3 else ""
        if word3 in ("RR73", "73"):
            step4 = _qso.get("step4_msg", "")
            nxt = step4 if step4 else f"{dx} {me} 73"
            _qso["state"] = 6
            _qso["next_msg"] = nxt
            _auto_tx["msg"] = nxt
            _ft8_broadcast({"type": "qso_state", "state": "sending_73", "msg": nxt,
                            "dx_call": dx, "my_call": me,
                            "snr_rcvd": _qso.get("snr_rcvd", ""),
                            "snr_sent": _qso.get("snr_sent", "")})
        elif len(word3) >= 2 and word3[0] == "R" and word3[1:].lstrip("+-").isdigit():
            # R-SNR 受信 → RR73へ進む（Rなし SNR に対してDXがR付き返信 = レポート交換成立）
            nxt = _qso["step3_msg"]
            _qso["state"] = 5
            _qso["next_msg"] = nxt
            _auto_tx["msg"] = nxt
            _ft8_broadcast({"type": "qso_state", "state": "got_report",
                            "msg": nxt, "snr": word3,
                            "dx_call": dx, "my_call": me, "tx_mode": _qso["tx_mode"]})
        # else: 無視 → step_snr_msg を再送し続ける
    elif state == 3 and dx_reply:
        # step2 送信後の応答を処理
        word3 = dx_reply[2] if len(dx_reply) >= 3 else ""
        if word3 in ("RR73", "73"):
            # DXがRR73/73送信 → 73で応答（CQ側・DX指定側共通）
            step4 = _qso.get("step4_msg", "")
            nxt = step4 if step4 else f"{dx} {me} 73"
            _qso["next_msg"] = nxt
            _qso["state"] = 6
            _auto_tx["msg"] = nxt
            _ft8_broadcast({"type": "qso_state", "state": "sending_73", "msg": nxt,
                            "dx_call": dx, "my_call": me,
                            "snr_rcvd": _qso["snr_rcvd"],
                            "snr_sent": _qso["snr_sent"]})
        elif (len(word3) >= 2 and word3[0] == "R"
              and word3[1:].lstrip("+-").isdigit()):
            # DXからR-SNRが返ってきた → RR73を送信（CQ側・DX指定側共通）
            nxt = _qso["step3_msg"]
            _qso["state"] = 5
            _qso["next_msg"] = nxt
            _auto_tx["msg"] = nxt
            _ft8_broadcast({"type": "qso_state", "state": "retry_rr73", "msg": nxt,
                            "dx_call": dx, "my_call": me,
                            "snr_rcvd": _qso["snr_rcvd"],
                            "snr_sent": _qso["snr_sent"]})
        # else: SNR再送・グリッド等は無視 → step2 を再送し続ける
    elif state == 5 and dx_reply:
        # step3(RR73) 送信後 → 73/RR73 で即QSO完了（こちらから73は不要）
        word3 = dx_reply[2] if len(dx_reply) >= 3 else ""
        if word3 in ("73", "RR73"):
            _qso["active"] = False
            _qso["state"] = 6
            _auto_tx["active"] = False
            _cq_last_done.update({"dx": dx, "t": time.time()})
            _ft8_broadcast({"type": "qso_done", "dx_call": dx, "my_call": me,
                            "snr_rcvd": _qso["snr_rcvd"],
                            "snr_sent": _qso["snr_sent"]})
        else:
            _auto_tx["msg"] = _qso["step3_msg"]  # RR73 再送
            _ft8_broadcast({"type": "qso_state", "state": "retry_rr73",
                            "msg": _qso["step3_msg"],
                            "dx_call": dx, "my_call": me, "tx_mode": _qso["tx_mode"]})
    elif state == 6:
        # v4.21: ここで完了にしない。RR73 受信の復号が送信開始に間に合わず、そのTXで
        # 古いメッセージ(R-SNR等)を送った場合、ここで完了させると 73 が一度も送られずに
        # QSO が終わっていた(「RR73 の後に 73 が流れない」)。完了判定は 73 を実際に送信した
        # 時点の _ft8_auto_tx_worker 側に一本化し、ここでは 73 を送信待ちのまま保持する。
        step4 = _qso.get("step4_msg", "")
        nxt = step4 if step4 else f"{dx} {me} 73"
        if _auto_tx.get("msg") != nxt or not _auto_tx.get("active"):
            _auto_tx["msg"] = nxt
            _auto_tx["active"] = True
    return dx_best is not None


def _ft8_jt9_worker(wav_path: str, period_n: int, utc_sec: int,
                    depth_override: "int | None" = None,
                    emit_display: bool = True, run_qso: bool = True,
                    period_epoch: "float | None" = None):
    """mfsk-decode によるFT8/FT4デコードをバックグラウンドで実行し、ストリーミングブロードキャスト。
    デコードが完了し次第 decode_msg を逐次送信 → Androidが徐々にデコード欄を埋める。
    depth_override: 指定時は --depth をこの値で上書き（2段の早期復号で depth=1 高速化用）。
    emit_display=False: decode_msg/decode_done/ALL.TXT を抑止（2段の早期復号=返信専用）。
    run_qso=False:     QSO ステートマシンを実行しない（2段のフル復号=表示専用。SM二重遷移防止）。"""
    global _ft8_last_decode_info, _mfsk_binary_warning_sent
    _jt9_decode_done.clear()
    all_msgs = []
    _advanced = False
    # v4.12: run_qso="fallback" = 2段のフル復号。早期がこのピリオドの返信を処理済みなら SM なし
    _is_early = (run_qso is True) and (not emit_display)
    if run_qso == "fallback":
        run_qso = not (period_epoch is not None and _qso_sm_done_epoch == period_epoch)
    try:
        if not os.path.isfile(_MFSK_DECODE_BIN):
            if not _mfsk_binary_warning_sent:
                _mfsk_binary_warning_sent = True
                _ft8_broadcast({"type": "system_msg",
                                "msg": T("mfsk-decode ビルド未完了。UPDATE画面で「Update Pi」を実行してください（10〜20分）",
                                         "mfsk-decode is not built yet. Run \"Update Pi\" on the UPDATE screen (10-20 min).")})
            _ft8_broadcast({"type": "decode_done", "period": period_n, "utc_sec": utc_sec, "count": 0})
            return
        _mfsk_binary_warning_sent = False
        cmd = [_MFSK_DECODE_BIN]
        if _ft8_is_ft4:
            cmd.append("--ft4")

        # 自局・相手局コールサインをmfsk-decodeに渡してハッシュテーブルを事前構築
        my_call = _qso.get("my_call", "").strip() or _ft8_my_call.strip()
        dx_call = _qso.get("dx_call", "").strip() if _qso.get("active") else ""
        if not dx_call:
            dx_call = _last_compound_dx or next(
                (c for c in sorted(_ft8_known_calls) if "/" in c), "")
        if my_call:
            cmd += ["-c", my_call]
        if dx_call:
            cmd += ["-x", dx_call]
        # セッション中に確認された全コンパウンドコールをハッシュテーブルに追加
        for kc in sorted(_ft8_known_calls):
            if "/" in kc and kc != dx_call and kc != my_call:
                cmd += ["-k", kc]

        # SICラウンド数 (depth 1/2/3 → jt9 -d 相当)。depth_override 指定時はそれを優先（2段の早期=1）
        cmd += ["--depth", str(depth_override if depth_override else _ft8_decode_depth)]

        # フィルター帯域を mfsk-decode に直接渡す (jt9 と異なり WAV 前処理が不要)
        if _ft8_decode_filter:
            centers = [c for c, _ in _ft8_decode_filter]
            rngs    = [r for _, r in _ft8_decode_filter]
            flow    = max(100,  min(centers) - max(rngs) * 2)
            fhigh   = min(3000, max(centers) + max(rngs) * 2)
            cmd += ["--freq-min", str(flow), "--freq-max", str(fhigh)]

        cmd.append(wav_path)
        t1 = time.time()
        proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        try:
            for line in proc.stdout:
                line = line.strip()
                if not line:
                    continue
                try:
                    m = _json.loads(line)
                    # post-filter: フィルター帯域外を除去
                    if _ft8_decode_filter and not any(
                        abs(m.get("freq", 0) - center) <= rng
                        for center, rng in _ft8_decode_filter
                    ):
                        continue
                    # mfsk-decode が ";" で2メッセージを1行出力することがあるため分割
                    raw_msg = m.get("msg", "")
                    sub_msgs = [s.strip() for s in raw_msg.split(";") if s.strip()]
                    if not sub_msgs:
                        sub_msgs = [raw_msg]
                    for sub in sub_msgs:
                        sub_m = dict(m); sub_m["msg"] = sub
                        # <...> ハッシュをQSOコンテキストで解決
                        resolved = _resolve_unknown_hashes([sub_m])
                        sub_m = resolved[0]
                        # 逐次ブロードキャスト: デコード完了した局から順に送信
                        _snr  = int(round(sub_m.get("snr",  0)))
                        _dt   = round(sub_m.get("dt", 0.0), 2)
                        _freq = int(round(sub_m.get("freq", 0)))
                        _msg  = sub_m.get("msg", "")
                        if emit_display:
                            _ft8_broadcast({
                                "type": "decode_msg",
                                "period": period_n,
                                "utc_sec": utc_sec,
                                "freq": _freq,
                                "snr":  _snr,
                                "dt":   _dt,
                                "msg":  _msg,
                            })
                            # PSKReporter へスポット追加(有効時のみ)。RF = ダイヤル周波数 + 音声オフセット(USB)
                            if _pskr.enabled:
                                _scall, _sgrid = _pskr_extract(_msg)
                                if _scall:
                                    _rf = int(radio_cache.get("freq", 0) or 0) + _freq
                                    _mode = "FT4" if _ft8_is_ft4 else "FT8"
                                    _tsec = int(period_epoch) if period_epoch else int(time.time())
                                    _pskr.add_spot(_scall, _sgrid, _rf, _snr, _mode, _tsec)
                        all_msgs.append(sub_m)
                        # v5.04: 相手の返事が読めたら、他の局の復号を待たずにすぐ次の文へ進める。
                        #   以前は全局の復号が終わるまで進まず、送信が始まってしまい古い文を送っていた。
                        if run_qso and not _advanced and _ft8_is_dx_reply(sub_m.get("msg", "")):
                            _advanced = _ft8_qso_advance([sub_m], period_epoch, _is_early)
                            if _advanced:
                                print(f"[qso] advanced at {time.time()-t1:.2f}s of decode: {sub_m.get('msg','')!r}")
                                _jt9_decode_done.set()
                                if _is_early: _ft8_early_done.set()
                        # ALL.TXT に追記 (WSJT-X 互換フォーマット)。早期(表示なし)復号では追記しない
                        if emit_display:
                            try:
                                # utc_sec は「分内の秒(0-59)」なので、ここでは必ずピリオド開始の
                                # 実エポック(period_epoch)を使う。未指定時のみ現在時刻でフォールバック。
                                _epoch = period_epoch if period_epoch is not None else time.time()
                                _all_line = _all_txt_line(_epoch, False, _snr, _dt, _freq, _msg)
                                with open(_ALL_TXT_PATH, "a", encoding="utf-8") as _f:
                                    _f.write(_all_line)
                            except Exception:
                                pass
                except Exception as e:
                    print(f"[mfsk_decode] parse: {e!r} line={line!r}")
            proc.wait(timeout=5.0)
        except subprocess.TimeoutExpired:
            proc.kill()

        msgs = all_msgs
        elapsed = time.time() - t1
        print(f"[mfsk_decode] took {elapsed:.2f}s period={period_n} utc={utc_sec}s decoded={len(msgs)}")
        _ft8_last_decode_info = {"decoded": len(msgs), "period": period_n}
        if emit_display:
            _ft8_broadcast({
                "type": "decode_done",
                "period": period_n,
                "utc_sec": utc_sec,
                "count": len(msgs),
            })
        # QSO state machine: run_qso=False(2段のフル=表示専用)では実行しない → SM二重遷移を防ぐ
        # v5.04: 相手の返事は上の読み取りループの中で処理済みのことが多い。残り(返事なしの時の処理)だけここで行う
        if run_qso and not _advanced:
            _ft8_qso_advance(msgs, period_epoch, _is_early)
        # CQ AUTO: QSO未開始のとき、自分宛の返信を検出したら自動QSO開始
        if _cq_auto.get("active") and not _qso.get("active") and msgs:
            me_cq = _cq_auto["my_call"].upper()
            def _shc(t): return t[1:-1] if t.startswith('<') and t.endswith('>') else t
            def _is_new_call(m):
                # v4.21: 新規の呼び出し(グリッド/なし/レポート)だけを QSO 開始の対象にする。
                # 直前の QSO 相手が遅れて送ってくる 73 / RR73 / RRR まで拾うと、終わった相手に
                # SNR を送り続けて Stream が止まっていた。直前の相手は数ピリオド無視する。
                p = m["msg"].upper().split()
                if len(p) < 2 or _shc(p[0]) != me_cq:
                    return False
                w3 = p[2] if len(p) >= 3 else ""
                if w3 in ("73", "RR73", "RRR"):
                    return False
                if (_shc(p[1]) == _cq_last_done.get("dx")
                        and time.time() - _cq_last_done.get("t", 0) < 60):
                    return False
                return True
            cq_replies = [m for m in msgs if _is_new_call(m)]
            if cq_replies:
                # 複数局が同時に呼んできたら、送信開始が一番早い局(dt最小)に応答する。
                # 同点は最初に出てきた順で安定。
                reply  = min(cq_replies, key=lambda m: m.get("dt", 0.0))
                parts  = reply["msg"].upper().split()
                dx_tok  = parts[1]          # 送信文用(ハッシュの <CALL> はそのまま使う)
                dx_call = _shc(dx_tok)      # 照合用(SM は <> を外して比較する)
                snr    = reply.get("snr", 0)
                snr_str = f"+{snr:02d}" if snr >= 0 else f"{snr:03d}"
                step2  = f"{dx_tok} {me_cq} {snr_str}"   # CQ発信側: Rなし
                step3  = f"{dx_tok} {me_cq} RR73"
                _qso["active"]     = True
                _qso["dx_call"]    = dx_call
                _qso["my_call"]    = me_cq
                _qso["state"]      = 3   # step2送信待ち
                _qso["tx_mode"]    = _cq_auto["mode"]
                _qso["auto_seq"]   = False
                _qso["audio_freq"] = _cq_auto["audio_freq"]
                _qso["step1_msg"]  = ""
                _qso["step2_msg"]  = step2
                _qso["step3_msg"]  = step3
                # CQ発信側: DXの73受信後は73送らずCQ再開。DX が RR73 を返した時だけ 73 を送る。
                # v4.21: 複合コール(<JA1XXX/1>)でも送れるよう、ハッシュ表記のまま 73 文を用意しておく
                _qso["step4_msg"]  = f"{dx_tok} {me_cq} 73"
                _qso["next_msg"]   = step2
                _qso["snr_rcvd"]   = str(snr)
                _qso["snr_sent"]   = snr_str   # CQ発信側: Rなし
                _qso["snr_dx_peak"]= snr
                _qso["cq_sender"]  = True
                _auto_tx["active"]    = True
                _auto_tx["msg"]       = step2
                _auto_tx["mode"]      = _cq_auto["mode"]
                _auto_tx["audio_freq"]= _cq_auto["audio_freq"]
                print(f"[cq_auto] auto QSO: {dx_call} snr={snr} dt={reply.get('dt',0.0)} (earliest of {len(cq_replies)})")
                _ft8_broadcast({"type": "qso_state", "state": "got_report",
                                "dx_call": dx_call, "msg": step2,
                                "tx_mode": _cq_auto["mode"]})
    except Exception as e:
        print(f"[mfsk_decode] worker error: {e}")
    finally:
        _jt9_decode_done.set()
        if _is_early: _ft8_early_done.set()
        try: os.unlink(wav_path)
        except Exception: pass


def _ft8_finished_during(msg: str, since: float) -> bool:
    """v5.04: msg の宛先との交信が、since 以降(=この送信枠に入ってから)に終わったか(相手の 73 を復号した)"""
    p = msg.upper().split()
    return (len(p) >= 2 and p[0].strip("<>") == _cq_last_done.get("dx")
            and _cq_last_done.get("t", 0.0) >= since)


def _ft8_resume_cq() -> str:
    """v5.04: CQ AUTO 中で交信がなければ、送信文を CQ に戻して返す。戻せない時は空文字"""
    if not _cq_auto.get("active") or _qso.get("active") or not _cq_auto.get("msg"):
        return ""
    _auto_tx["msg"]        = _cq_auto["msg"]
    _auto_tx["mode"]       = _cq_auto["mode"]
    _auto_tx["audio_freq"] = _cq_auto["audio_freq"]
    _auto_tx["active"]     = True
    _ft8_broadcast({"type": "cq_auto_restart", "msg": _cq_auto["msg"]})
    return _cq_auto["msg"]


def _ft8_auto_tx_worker(msg: str, audio_freq: int, period_utc: int = -1):
    """AutoTX: FT8メッセージをPCM生成→aplayで送出する。"""
    global _ft8_tx_active, _ft8_tx_aplay_proc
    if _ft8_tx_active:
        return
    # msg はスレッド起動時点（ピリオド境界）の _auto_tx["msg"] が渡される。
    # デコードとTXワーカーは同時に開始するため、jt9完了を待っても
    # 更新されたメッセージは得られない。即座にTXを開始する。
    if not _auto_tx.get("active") or not msg:
        return
    _ft8_tx_active = True
    # period_utc が渡されていればそれを使う（time.time()の再計算でズレない）
    _tx_p = 7.5 if _ft8_is_ft4 else 15.0
    now_f = time.time()
    tx_utc = period_utc if period_utc >= 0 else int(int(now_f / _tx_p) * _tx_p) % 60
    print(f"[auto_tx] TX start: utc={tx_utc}s mode={_auto_tx['mode']} ft4={_ft8_is_ft4} msg={msg!r}")
    _ft8_broadcast({"type": "tx_pending", "msg": msg,
                    "wait_sec": 0, "utc_at_tx": tx_utc})
    mute_sec = 7.0 if _ft8_is_ft4 else 14.0  # FT4=~5s audio, FT8=~12.6s audio
    _mgr_sub.mute(mute_sec)
    try:
        subprocess.run(["pkill", "-9", "aplay"], capture_output=True)
        time.sleep(0.1)
        rigctl_cmd("T 1")
        time.sleep(0.3)
        # v5.04: PTT の準備の間に相手の 73 を復号した → 終わった相手には送らない。CQ AUTO 中は CQ を出し、それ以外は送信しない
        if _ft8_finished_during(msg, int(now_f / _tx_p) * _tx_p) and not _qso.get("active"):
            _cq = _ft8_resume_cq()
            print(f"[auto_tx] QSO done before audio: {msg!r} -> {_cq!r}")
            _ft8_broadcast({"type": "tx_pending", "msg": _cq, "wait_sec": 0, "utc_at_tx": tx_utc, "replace": True})
            if not _cq:
                return
            msg = _cq
        # v5.04: PTT の準備(約0.5秒)の間に復号が終わって文が進んでいれば、音を出す前に差し替える
        _cur = (_auto_tx.get("msg") or "").strip()
        if _qso.get("active") and _auto_tx.get("active") and _cur and _cur.upper() != msg.upper():
            print(f"[auto_tx] msg updated before audio: {msg!r} -> {_cur!r}")
            msg = _cur
            _ft8_broadcast({"type": "tx_pending", "msg": msg, "wait_sec": 0,
                            "utc_at_tx": tx_utc, "replace": True})
        pcm_data = _ft8_get_pcm(msg, audio_freq, 48000, is_ft4=_ft8_is_ft4)
        pcm_sec = len(pcm_data) / 2 / 48000
        print(f"[auto_tx] PCM samples={len(pcm_data)//2} duration={pcm_sec:.2f}s ft4={_ft8_is_ft4}")
        def _start_aplay(pcm: bytes):
            p = subprocess.Popen(
                ["aplay", "-D", _alsa_playback_dev, "-f", "S16_LE", "-r", "48000", "-c", "1"],
                stdin=subprocess.PIPE, stderr=subprocess.PIPE
            )
            def _feed():
                try:
                    p.stdin.write(pcm)
                    p.stdin.close()
                except (BrokenPipeError, ValueError, OSError):
                    pass  # 出し直しで kill した場合もここに来る
            # 書き込みは別スレッド(パイプへの書き込みは再生終了近くまでブロックするため、
            # その間も下の監視ループで「メッセージ更新→出し直し」を判定できるようにする)
            threading.Thread(target=_feed, daemon=True).start()
            return p
        _slot_start = int(now_f / _tx_p) * _tx_p
        def _fit_slot(pcm: bytes) -> bytes:
            # v4.25: 送信が遅れて始まると末尾が次の(相手の)周期に食い込み、返信の頭を潰す。
            #   周期末-0.1s までに終わるよう、はみ出す分だけ先頭を削る(WSJT-X の遅れ送信と同じ考え方)。
            #   削るのは最大でも全体の 1/4 まで。
            sec = len(pcm) / 2 / 48000
            over = (time.time() - _slot_start) + sec + 0.15 - (_tx_p - 0.1)
            if over <= 0:
                return pcm
            cut = int(over * 48000) * 2
            if cut >= len(pcm) // 4:
                return pcm
            print(f"[auto_tx] late start: trim head {over:.2f}s so TX ends in slot")
            return pcm[cut:]
        proc = _start_aplay(_fit_slot(pcm_data))
        _ft8_tx_aplay_proc = proc
        _t0 = time.time()
        _late_lim = _FT4_LATE_RESTART_S if _ft8_is_ft4 else _FT8_LATE_RESTART_S
        _restarted = False
        _aborted = False
        while True:
            try:
                proc.wait(timeout=0.05)
                break
            except subprocess.TimeoutExpired:
                pass
            if time.time() - _t0 > 20:
                proc.kill(); break
            # v5.04: 送信中に相手の 73 を復号した。間に合えば CQ(または次に呼んできた局への文)に差し替え、
            #   間に合わなければ何秒たっていてもすぐ止める(以前は枠の頭から4秒を過ぎると RR73 を最後まで送っていた)
            _fin = not _aborted and _ft8_finished_during(msg, _slot_start)
            if _fin:
                _nxt = _auto_tx.get("msg") if (_qso.get("active") and _auto_tx.get("active")) else _ft8_resume_cq()
                if not _nxt or _restarted or time.time() - _slot_start > _late_lim:
                    print(f"[auto_tx] 73 received at +{time.time()-_slot_start:.2f}s — TX stopped: {msg!r}")
                    try: proc.kill()
                    except Exception: pass
                    _restarted = True
                    _aborted = True
                    continue
            # v4.12: 送信開始直後に QSO 完了が確定(相手の73/RR73をフル復号で受信)→ 不要な送信を止める
            # v5.04: CQ AUTO 中も止める(以前は終わった相手に RR73 をもう1周期送っていた)
            if (not _restarted and not _auto_tx.get("active") and not _qso.get("active")
                    and time.time() - _slot_start <= _late_lim):
                print(f"[auto_tx] QSO done at +{time.time()-_slot_start:.2f}s — TX aborted: {msg!r}")
                try: proc.kill()
                except Exception: pass
                _restarted = True
                _aborted = True
                continue
            # v4.12: Pi 側の復号が送信開始後に終わって QSO が進んだ → 新メッセージで出し直す
            if _restarted or not _auto_tx.get("active") or not (_qso.get("active") or _fin):
                continue
            new_msg = (_auto_tx.get("msg") or "").strip()
            if not new_msg or new_msg.upper() == msg.upper():
                continue
            if time.time() - _slot_start > _late_lim:
                _restarted = True   # 期限切れ: 今回はこのまま、次の送信ピリオドで新メッセージ
                print(f"[auto_tx] msg updated too late ({time.time()-_slot_start:.2f}s) — next period: {new_msg!r}")
                continue
            try:
                new_pcm = _ft8_get_pcm(new_msg, audio_freq, 48000, is_ft4=_ft8_is_ft4)
            except Exception as _e:
                print(f"[auto_tx] restart encode failed: {_e}"); _restarted = True; continue
            _late = time.time() - _slot_start
            if _late > _late_lim:
                _restarted = True
                print(f"[auto_tx] restart skipped (encode late {_late:.2f}s)"); continue
            try: proc.kill()
            except Exception: pass
            try: proc.wait(timeout=1)
            except Exception: pass
            proc = _start_aplay(_fit_slot(new_pcm))
            _ft8_tx_aplay_proc = proc
            print(f"[auto_tx] RESTART +{_late:.2f}s: {msg!r} -> {new_msg!r}")
            msg = new_msg
            _restarted = True
            _ft8_broadcast({"type": "tx_pending", "msg": msg, "wait_sec": 0,
                            "utc_at_tx": tx_utc, "replace": True})
        print(f"[auto_tx] aplay finished in {time.time()-_t0:.2f}s")
        if _aborted:
            # v5.04: 止めた送信は「送信済み」にしない。画面に出した送信の行も消す
            _ft8_broadcast({"type": "tx_pending", "msg": "", "wait_sec": 0, "utc_at_tx": tx_utc, "replace": True})
            return
        _ft8_broadcast({"type": "auto_tx_sent", "msg": msg, "utc_at_tx": tx_utc})
        # v4.50: 送信も ALL.TXT に残す(アプリが切れていた間の交信を後から補えるように)
        try:
            with open(_ALL_TXT_PATH, "a", encoding="utf-8") as _f:
                _f.write(_all_txt_line(_slot_start, True, 0, 0.0, int(audio_freq), msg))
        except Exception:
            pass
        # QSO state 6: 73(step4)を実際に送信した場合のみ完了とする
        # TX開始後にデコードでstate=6になったとき73はまだ未送信なので次のTXで送る
        if _qso.get("active") and _qso.get("state") == 6:
            dx_done = _qso["dx_call"]
            me_done = _qso["my_call"]
            snr_r   = _qso.get("snr_rcvd", "")
            snr_s   = _qso.get("snr_sent", "")
            step4   = _qso.get("step4_msg", "")
            done_msg = (step4 if step4 else f"{dx_done} {me_done} 73").upper().strip()
            if msg.upper().strip() == done_msg:
                _qso["active"] = False
                _auto_tx["active"] = False
                _cq_last_done.update({"dx": dx_done, "t": time.time()})
                _ft8_broadcast({"type": "qso_done",
                                "dx_call": dx_done, "my_call": me_done,
                                "snr_rcvd": snr_r, "snr_sent": snr_s})
            # else: 73以外を送信済み → _auto_tx["msg"]の73を次のTXピリオドで送る
        # v5.04: RR73 を送っても相手から何も来ない(73 を送らない局・聞こえなくなった局)まま送り続けない
        elif _qso.get("active") and _qso.get("state") == 5 and msg.upper().strip() == (_qso.get("step3_msg") or "").upper().strip():
            if _rr73_run["msg"] != msg:
                _rr73_run.update({"msg": msg, "n": 0})
            _rr73_run["n"] += 1
            if _rr73_run["n"] >= _RR73_MAX_UNANSWERED:
                print(f"[auto_tx] RR73 sent {_rr73_run['n']} times without reply — QSO done")
                _rr73_run.update({"msg": "", "n": 0})
                _qso["active"] = False
                _auto_tx["active"] = False
                _cq_last_done.update({"dx": _qso["dx_call"], "t": time.time()})
                _ft8_broadcast({"type": "qso_done", "dx_call": _qso["dx_call"], "my_call": _qso["my_call"],
                                "snr_rcvd": _qso.get("snr_rcvd", ""), "snr_sent": _qso.get("snr_sent", "")})
        # Safety: QSOが非アクティブになっていたらauto_txも停止
        # CQ AUTOモード（QSO待機中）は除外 — CQ AUTO は継続して送信し続ける
        if not _qso.get("active") and not _cq_auto.get("active"):
            _auto_tx["active"] = False
    except Exception as e:
        print(f"[auto_tx] error: {e}")
        _ft8_broadcast({"type": "auto_tx_error", "error": str(e)})
        _auto_tx["active"] = False  # エラー後にTXループが続かないよう停止
    finally:
        rigctl_cmd("T 0")
        _ft8_tx_active = False
        _ft8_tx_aplay_proc = None


def _ft8_decode_loop():
    global _ft8_decode_running
    print("[ft8_decode] started")
    while _ft8_decode_running:
        # 次のFT8/FT4ピリオド境界まで待機
        # 注: 録音直後は now がピリオド境界に非常に近い（例: 30.004s）ため
        # (int(now/P)+1)*P だと次の次に飛ばしてしまう。
        # 現在ピリオドの開始から 0.5s 以内なら そのピリオドをそのまま処理する。
        period_s = 7.5 if _ft8_is_ft4 else FT8_PERIOD_S
        now = time.time()
        current_start = int(now / period_s) * period_s
        elapsed = now - current_start
        if elapsed < 0.5:
            next_start = current_start   # このピリオドをすぐ処理
        else:
            next_start = current_start + period_s
        wait = next_start - now
        if wait > 0.05:
            time.sleep(wait - 0.05)
        while time.time() < next_start:
            time.sleep(0.002)

        if not _ft8_decode_running:
            break

        period_s = 7.5 if _ft8_is_ft4 else FT8_PERIOD_S
        period_start = time.time()
        utc_sec  = int(period_start) % 60
        if _ft8_is_ft4:
            period_n = int(period_start / 7.5) % 8
        else:
            period_n = (utc_sec // 15) % 4

        # ピリオド開始を即座に通知（ウォーターフォールの横線タイミング用）
        _ft8_broadcast({"type": "period_start", "period": period_n, "utc_sec": utc_sec})

        # QSO 送信は AUTO TX に委譲（_auto_tx["msg"] を更新して AUTO TX が送信）

        # CQ AUTOモード: QSO完了後/未開始時にCQ送信を再開
        if _cq_auto.get("active") and not _qso.get("active") and not _auto_tx.get("active"):
            _auto_tx["active"]    = True
            _auto_tx["msg"]       = _cq_auto["msg"]
            _auto_tx["mode"]      = _cq_auto["mode"]
            _auto_tx["audio_freq"]= _cq_auto["audio_freq"]
            _ft8_broadcast({"type": "cq_auto_restart", "msg": _cq_auto["msg"]})

        # AutoTX: このピリオドがTX担当なら送信して次ピリオドへ
        if _auto_tx["active"] and not _ft8_tx_active and _auto_tx["msg"]:
            with _ft8_rx_clients_lock:
                has_clients = bool(_ft8_rx_clients)
            if not has_clients:
                _gone = _ft8_clients_gone_at
                if _gone > 0 and (time.time() - _gone) < _FT8_CLIENT_GRACE_S:
                    # v4.12: スマホ回線の瞬断中。猶予内なので Pi の判断で送信を続ける
                    print(f"[ft8_decode] no SSE clients for {time.time()-_gone:.0f}s — continuing TX (grace)")
                else:
                    # 猶予切れ(または一度も接続なし): 安全のため AUTO/CQ AUTO/QSO を停止
                    if _auto_tx.get("active") or _cq_auto.get("active") or _qso.get("active"):
                        print("[ft8_decode] no SSE clients beyond grace — AUTO/QSO stopped")
                    _auto_tx["active"] = False
                    _cq_auto["active"] = False
                    _qso["active"] = False
                    _wait = period_start + period_s - time.time()
                    if _wait > 0:
                        time.sleep(_wait)
                    continue
            is_even = period_n % 2 == 0
            should_tx = (is_even and _auto_tx["mode"] == "even") or                         (not is_even and _auto_tx["mode"] == "odd")
            if should_tx:
                # 直前のRXピリオドのデコード+QSO遷移が _auto_tx["msg"] を次ステップへ更新する
                # のを短時間待ってから送信する。2段デコードOFF(既定)では復号がピリオド末
                # (=このTX境界)に走るため、待たないと返信を受けても応答が1ターン遅れる。
                # FT8/FT4は数秒の送信遅れ(DT)を許容するので、復号完了まで最大2s待つ。
                # 2段ON時は早期復号で境界前に更新済みのため待たない(不要な遅延回避)。
                # v5.04: 2段ONでも早期復号が長引いていれば待つ。CQ AUTO 中は呼んできた局がいるかもしれないので短く待つ
                if _ft8_two_stage:
                    if _qso.get("active") or _cq_auto.get("active"):
                        _ft8_early_done.wait(timeout=(0.7 if _ft8_is_ft4 else 1.5))
                elif _qso.get("active"):
                    _jt9_decode_done.wait(timeout=(1.0 if _ft8_is_ft4 else 2.0))
                elif _cq_auto.get("active"):
                    _jt9_decode_done.wait(timeout=(0.5 if _ft8_is_ft4 else 1.0))
                # v5.04: 上で待っている間に相手の 73 を復号して交信が終わった → この枠から CQ を再開する
                if not _auto_tx.get("active"):
                    _ft8_resume_cq()
                threading.Thread(
                    target=_ft8_auto_tx_worker,
                    args=(_auto_tx["msg"], _auto_tx["audio_freq"], utc_sec),
                    daemon=True
                ).start()
                # 次のピリオド境界まで待機（continueするとelapsed<0.5でスピンループになりSSEキューが溢れる）
                _wait = period_start + period_s - time.time()
                if _wait > 0:
                    time.sleep(_wait)
                continue

        # v4.25: 以前は境界の時点で自局TXが終わっていないとこのRX周期を丸ごと捨てていた。
        #   FT8 は復号待ち(最大2s)+PTT/エンコード+12.64sの音声でTX末尾が次周期に食い込みやすく、
        #   その場合相手の返信周期を毎回捨てる→同じ文を送り続ける(次に進まない)原因になっていた。
        #   (FT4 は 1s+5.04s で 7.5s に収まるので起きない)。TX末尾は mute で無音化されるので、
        #   そのまま録音して相手の返信を復号する。
        if _ft8_tx_active:
            print(f"[ft8_decode] TX still active at period={period_n} start — recording anyway")

        # _mgr_sub を購読してFT8/FT4ピリオド分の12kHz PCMを収集
        period_bytes = int(FT8_SAMPLE_RATE * period_s) * 2
        # 2段: 周期末より手前(信号本体ぶん)で早期復号を起動するためのバイト数
        _early_tail = _FT4_EARLY_TAIL_S if _ft8_is_ft4 else _FT8_EARLY_TAIL_S
        _early_bytes = int(FT8_SAMPLE_RATE * max(0.0, period_s - _early_tail)) * 2
        _early_launched = False
        _mgr_sub.ensure("12000")
        sid, q = _mgr_sub.subscribe(maxsize=512)
        pcm = bytearray()
        deadline = period_start + period_s
        try:
            while len(pcm) < period_bytes and _ft8_decode_running:
                rem = deadline - time.time()
                if rem <= 0:
                    break
                try:
                    chunk = q.get(timeout=min(0.5, rem + 0.1))
                    pcm.extend(chunk)
                    # 2段デコード: 早期(返信用)ぶんが溜まったら depth1・表示なしで先行起動
                    if _ft8_two_stage and not _early_launched and len(pcm) >= _early_bytes:
                        _early_launched = True
                        try:
                            _ewav = _ft8_pcm_to_wav(bytes(pcm[:_early_bytes]))
                            _ft8_early_done.clear()
                            threading.Thread(
                                target=_ft8_jt9_worker,
                                args=(_ewav, period_n, utc_sec, 1, False, True),
                                kwargs={"period_epoch": period_start},
                                daemon=True,
                            ).start()
                        except Exception as _ee:
                            print(f"[ft8_decode] early decode launch error: {_ee}")
                except _queue.Empty:
                    if time.time() >= deadline:
                        break
                    # arecord が USB リセット等で死んだら再起動して録音継続
                    if _mgr_sub.proc and _mgr_sub.proc.poll() is not None:
                        print(f"[ft8_decode] arecord died — restarting capture")
                        _mgr_sub.unsubscribe(sid)
                        _mgr_sub.ensure("12000")
                        sid, q = _mgr_sub.subscribe(maxsize=512)
        finally:
            _mgr_sub.unsubscribe(sid)

        if not _ft8_decode_running or len(pcm) < period_bytes // 4:
            continue

        # WAVに書いてmfsk-decodeをバックグラウンドスレッドで起動（次ピリオドの録音をブロックしない）
        fd, wav_path = -1, ""
        try:
            fd, wav_path = tempfile.mkstemp(suffix=".wav")
            os.close(fd); fd = -1

            pcm_raw = bytes(pcm[:period_bytes])
            try:
                import numpy as _np
                _smp = _np.frombuffer(pcm_raw, dtype=_np.int16).astype(_np.float32)
                _peak = float(_np.max(_np.abs(_smp)))
                _rms  = float(_np.sqrt(_np.mean(_smp ** 2)))
                print(f"[ft8_decode] period={period_n} utc={utc_sec}s pcm={len(pcm)//2}/{period_bytes//2}smp peak={_peak:.0f} rms={_rms:.1f}")
                if _peak > 16384.0:
                    _smp = _smp * (16384.0 / _peak)
                pcm_write = _np.clip(_smp, -32768, 32767).astype(_np.int16).tobytes()
            except Exception:
                pcm_write = pcm_raw

            with wave.open(wav_path, "wb") as wf:
                wf.setnchannels(1)
                wf.setsampwidth(2)
                wf.setframerate(FT8_SAMPLE_RATE)
                wf.writeframes(pcm_write)

            _wav_for_thread = wav_path
            wav_path = ""  # worker がファイル削除担当
            # 2段で早期復号が起動済みなら、フルは表示専用(QSO SMなし=二重遷移防止)。
            # 2段OFF or 早期が未起動(縁ケース)ならフルで QSO SM も実行。
            # v4.12: 2段でもフル復号は "fallback" — 早期が返信を拾えなかったピリオドは SM を実行
            _full_run_qso = True if ((not _ft8_two_stage) or (not _early_launched)) else "fallback"
            # QSO遷移を行うフル復号を起動する前にイベントをクリアしておく。こうすることで
            # 次のTX境界の待機(上記)が、このRX復号+QSO更新の完了を確実に待てる(競合回避)。
            if _full_run_qso:
                _jt9_decode_done.clear()
            threading.Thread(
                target=_ft8_jt9_worker,
                args=(_wav_for_thread, period_n, utc_sec, None, True, _full_run_qso),
                kwargs={"period_epoch": period_start},
                daemon=True
            ).start()
        except Exception as e:
            print(f"[ft8_decode] wav write error: {e}")
        finally:
            if fd >= 0:
                try: os.close(fd)
                except Exception: pass
            if wav_path:
                try: os.unlink(wav_path)
                except Exception: pass

    print("[ft8_decode] stopped")

rig_lock = threading.Lock()
vfo_toggle_lock = threading.Lock()  # /radio/vfo_toggle連打対策の排他ロック(rig_lockとは別)
radio_cache = {
    "freq": 0,
    "mode": "",
    "width": 0,
    "signal": 0.0,
    "tx": False,
    "power": 0.0,
    "sql": 0.0,
    "bk_in": 0,
    "tuner": 0,
    "rig_wpm": 0,
    "rf_out": 0.0,
    "alc": 0.0,
    # v4.21: 非選択側VFO(A/B機は反対側、Main/Sub機は操作していない側)の周波数・モード。
    #   sub_label は表示用の側名("A"/"B"/"Main"/"Sub")。読めない機種・側が不明な時は ""。
    "sub_freq": 0,
    "sub_mode": "",
    "sub_label": "",
    "sub_note": "",   # v4.50: IC-7110 の SUB 読み取り状況(調査用)
    "vfo_side": "",   # v4.50: IC-7110 でリグが選んでいる側("Main"/"Sub")。他の機種は ""
    "dualwatch": -1,  # v5.02: IC-7110 のデュアルワッチ(1=ON 0=OFF=SUBなし)。不明・他の機種は -1
    # v5.04: リグ本体のNR。nr_on は 1=ON 0=OFF -1=不明/非対応、nr_level は段階、nr_max はその機種の最大(0=不明)
    "nr_on": -1,
    "nr_level": 0,
    "nr_max": 0,
}

# --- バンドスコープ(CATスイープ)用 ---
_scope_lock = threading.Lock()   # 同時スイープの排他(連打・多重呼び出し対策)
_scope_active = False            # スイープ中はpoll_signalのSTRENGTH掃引をスキップさせる

current_model = None
current_cat = None
current_baud = None
current_ptt = ""
current_ptt_type = "RIG"
current_mod_auto = False   # v5.01: 変調入力の自動切替(アプリの RIG CONNECT のスイッチ。初期値 OFF)

# ★ rigctld の自動復旧(ptt・poll_rig・audio_tx の4箇所)はすべて
#   "current_model and current_cat" を条件にしている。これらは /radio/open でしか
#   設定されないため、fastapi を再起動すると失われ、rigctld が死んでも誰も再起動
#   できない状態に陥る。症状は「PTT が 500 で電波が出ない」「周波数・モードが変わ
#   らない」「S メーターが 0」で、アプリから手動で再接続するまで永久に直らない。
#   選択内容をファイルに残し、起動時に読み戻して復旧経路を生かしておく。
#   ※ ここでは rigctld を自動起動はしない。api.py は :8000 と :50000 の2プロセスで
#     動いており、両方が起動しようとすると互いの rigctld を kill し合うため。
_RIG_STATE_FILE = _FASTAPI_DIR / "rig_open.json"


def _save_rig_selection():
    try:
        _RIG_STATE_FILE.write_text(_json.dumps({
            "model": current_model, "cat": current_cat, "baud": current_baud,
            "ptt": current_ptt, "ptt_type": current_ptt_type, "mod_auto": current_mod_auto,
        }))
    except Exception as e:
        print(f"[rig_state] save failed: {e}", flush=True)


def _load_rig_selection():
    global current_model, current_cat, current_baud, current_ptt, current_ptt_type, current_mod_auto
    try:
        if not _RIG_STATE_FILE.exists():
            return
        d = _json.loads(_RIG_STATE_FILE.read_text())
        current_mod_auto = bool(d.get("mod_auto", False))
        if not d.get("model") or not d.get("cat"):
            return
        current_model    = int(d["model"])
        current_cat      = d["cat"]
        current_baud     = int(d.get("baud") or 38400)
        current_ptt      = d.get("ptt") or ""
        current_ptt_type = d.get("ptt_type") or "RIG"
        print(f"[rig_state] restored model={current_model} cat={current_cat} "
              f"baud={current_baud}", flush=True)
    except Exception as e:
        print(f"[rig_state] load failed: {e}", flush=True)


_load_rig_selection()

# ★ 音声デバイス選択(アプリの Audio (SPK/TX))も2プロセス間で共有する必要がある。
#   POST /radio/audio_device は :8000 のグローバル変数しか書き換えないため、音声
#   ストリームを配信する :50000 のプロセスには届かず、受信音声だけアプリの選択が
#   無視されて .env の既定デバイスが使われ続けていた。ファイル経由で共有する。
_ALSA_DEV_FILE = _FASTAPI_DIR / "alsa_dev.json"
_alsa_dev_mtime = 0.0


def _save_alsa_devices():
    try:
        _ALSA_DEV_FILE.write_text(_json.dumps({
            "capture": _alsa_capture_dev, "playback": _alsa_playback_dev,
        }))
    except Exception as e:
        print(f"[alsa_dev] save failed: {e}", flush=True)


def _resolve_alsa_dev(dev: str) -> str:
    """v4.20: 指定の "…CARD=名前…" のカードが存在しなければ、実在するUSB等の録音カードへ置き換える。
    リグを替えた(IC-705→FTX-1 等)のに取込デバイス設定が前のリグのカード名(CODEC 等)のまま残っていると、
    arecord が "Cannot get card index" で即終了し、APRS受信デコーダが起動→終了を繰り返していた。"""
    try:
        m = re.search(r"CARD=([^,]+)", dev or "")
        if not m:
            return dev
        cards = Path("/proc/asound/cards").read_text()
        names = re.findall(r"^\s*(\d+)\s+\[([^\]\s]+)\s*\]", cards, re.M)
        if any(n == m.group(1) for _, n in names):
            return dev
        for idx, name in names:
            low = name.lower()
            if low.startswith(("vc4", "headphones", "bcm2835", "hdmi")):
                continue
            if glob.glob(f"/proc/asound/card{idx}/pcm*c"):
                new = dev.replace(f"CARD={m.group(1)}", f"CARD={name}")
                print(f"[alsa_dev] card '{m.group(1)}' not found -> using '{name}' ({new})", flush=True)
                return new
    except Exception as e:
        print(f"[alsa_dev] resolve failed for {dev}: {e}", flush=True)
    return dev


def _load_alsa_devices():
    """Pick up a selection made by the other process. Cheap: only re-reads on mtime change."""
    global _alsa_capture_dev, _alsa_playback_dev, _alsa_dev_mtime
    try:
        st = _ALSA_DEV_FILE.stat()
    except Exception:
        return
    if st.st_mtime == _alsa_dev_mtime:
        return
    try:
        d = _json.loads(_ALSA_DEV_FILE.read_text())
        cap = (d.get("capture") or "").strip()
        pb  = (d.get("playback") or "").strip()
        if cap: _alsa_capture_dev = cap
        if pb:  _alsa_playback_dev = pb
        _alsa_dev_mtime = st.st_mtime
        print(f"[alsa_dev] loaded capture={_alsa_capture_dev} playback={_alsa_playback_dev}",
              flush=True)
    except Exception as e:
        print(f"[alsa_dev] load failed: {e}", flush=True)


_load_alsa_devices()

poll_started = False
poll_enabled = True
tx_in_progress = False
last_user_freq_change = 0
last_user_mode_change = 0
last_heartbeat = time.time()
last_ptt_state = 0
last_rig_ok = 0.0  # poll_rigがリグから正常応答を得た最終時刻(/radio/statusのrig_ok判定用)
# ★ /radio/open(接続操作)でrigctldを再起動している間は、リグに問い合わせできず rig_ok が
#   false になり、M5/アプリが接続直後に⚠(通信断)を一時表示していた。接続操作の直後は
#   リグから最初の正常応答が得られるまで(最長 _RIG_OPEN_GRACE_SEC 秒)rig_ok を true とみなす。
#   poll_rigのタイムアウト連発による自動再起動(=本当の通信断)はこの猶予の対象外。
_RIG_OPEN_GRACE_SEC = 20.0
_rig_open_started = 0.0  # 直近の /radio/open 開始時刻

rigctld_process = None
_rigctld_restarting = False
_timeout_streak = 0  # poll_rig タイムアウト連続回数（グローバル化してリスタート時にリセット）
_rigctld_restart_lock = threading.Lock()

# ---------------------------------------------------------------------------
# UDP ブロードキャストによるデバイス発見 (ポート 5001)
# Android アプリの「スキャン」ボタンからの検索要求に応答する
# ---------------------------------------------------------------------------
_UDP_DISCOVERY_PORT = 5001

def _udp_discovery_server():
    try:
        sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        sock.bind(('', _UDP_DISCOVERY_PORT))
        hostname = socket.gethostname()
        api_port   = int(os.environ.get("API_PORT",   8210))
        audio_port = int(os.environ.get("AUDIO_PORT", 8211))
        resp = f"WIFI_RIG_CTRL_HERE:{hostname}:{api_port}:{audio_port}".encode()
        print(f"[discovery] UDP listening on port {_UDP_DISCOVERY_PORT}", flush=True)
        while True:
            try:
                data, addr = sock.recvfrom(256)
                if data.strip() == b"WIFI_RIG_CTRL_DISCOVER":
                    sock.sendto(resp, addr)
            except Exception:
                pass
    except Exception as e:
        print(f"[discovery] error: {e}", flush=True)

threading.Thread(target=_udp_discovery_server, daemon=True).start()

# ---- VFO A/B or MAIN/SUB 判定(機種選択・接続のたびにrigctld再起動後に自動検出) ----
rig_vfo_mode = None  # "mainsub" | "ab" | None(未検出)
_last_vfo_sync = 0.0  # v4.20: Main/Sub操作側をリグから読み直した時刻
rig_ab_side = ""            # v4.21: A/B機で現在操作中の側("A"/"B")。""=不明(非選択側表示をしない)
rig_targetable_freq = False  # v4.21: HamlibでVFOを切り替えずに非選択側の周波数を読める機種か
_last_sub_poll = 0.0        # v4.21: 非選択側VFOを最後に読んだ時刻
_sub_poll_fails = 0         # v4.21: 非選択側VFOの読み取り失敗の連続回数(3回で接続中は読むのをやめる)

# ---- 機種固有のモード一覧(dump_capsの"Mode list:"から検出。C4FM/DSTAR等はここに含まれる) ----
current_mode_list = None  # 検出できるまではNone → /radio/modes等は静的な汎用リストにフォールバック
_FALLBACK_MODE_LIST = ["LSB", "USB", "CW", "CWR", "AM", "FM", "DIGL", "DIGU", "PKTLSB", "PKTUSB", "PKTFM"]

# Hamlibが理論値として報告するが実際のアマチュア無線機では使用できないモード。
# /radio/caps の mode list から除外してアプリのモード選択を整理する。
_HAMLIB_NOISE_MODES = {
    "ECSSUSB", "ECSSLSB",          # ECSS (Exalted Carrier SS) — 実機非対応
    "FAX",                           # HF FAX — アマチュア機では通常使用しない
    "SAM", "SAL", "SAH",             # Synchronous AM variants — 実機非対応
    "DSB",                           # Double Sideband — 実機非対応
    "AM-D", "AMN", "AMS",            # AM variants — 実機非対応
    "P25", "DPMR", "NXDN-VN", "NXDN-N", "DCR",  # 業務用デジタル規格 — アマチュア機非対応
    "PSK", "PSKR",                   # PSK31等はPKTUSB/PKTLSBで運用するため除外
}


_last_tx_debug: dict = {"status": "none", "aplay_rc": None, "aplay_err": "", "chunks": 0, "dev": ""}

aprs_running = False
aprs_seq = 0  # /aprs_start・/aprs_stop のたびに増分。バックグラウンドのCAT設定ワーカーが
              # 古い(=すでに上書きされた)要求で無線機を再度ONに戻してしまうのを防ぐ。
_rig_tx_latch_until = 0.0  # FTX-1内蔵モデムのAUTO BEACON送信(1秒未満で終わる)をM5側の
                            # ポーリングが確実に拾えるよう、検知後しばらくTX表示を保持する
aprs_thread = None
aprs_last_heartbeat = 0
aprs_freq = None
aprs_interval = None
normal_freq = None
aprs_use_gps = True
aprs_manual_lat = 0.0
aprs_manual_lon = 0.0
aprs_cfg = None
_last_rig_aprs_key: tuple | None = None  # (freq, baud, modem_sel) — 前回適用済みの値

# ---- APRS受信(ビーコン受信表示) ----
# ★ 受信はTX方式(DireWolf/FTX-1内蔵モデム)とは無関係に、常にPiのUSBオーディオを
#   direwolfでデコードして拾う。DireWolf-TX中はTX用direwolfがそのまま受信も兼ねる。
#   FTX-1-TX中/APRS停止中は、PTT設定なしの受信専用direwolfを裏で起動しておく。
aprs_rx_running = False
aprs_rx_thread = None
aprs_heard_lock = threading.Lock()
aprs_heard = []  # [{call, path, lat, lon, symbol, comment, heard_at}, ...] 新しい順
_aprs_direwolf_conf_kind = None  # (kind, baud) kind="tx"|"rx" — 直近に書いたdirewolf.confの種類

# ---- APRS受信通知(無線機のような「ビーコン受信」ポップアップ用) ----
aprs_notify_suppress_sec = 600  # 同一局の通知を再度出すまでの最短間隔。/aprs_configで更新される
_aprs_notify_last = {}  # call -> 直近に通知した時刻(epoch)
aprs_notify_queue = []          # M5用通知キュー(/aprs_notifyで払い出して消費)
aprs_notify_queue_android = []  # Android用通知キュー(/aprs_notify_androidで払い出して消費)

tx_started = False
tx_done = False
tx_watch_thread = None
tx_watch_running = False

_ft8_tx_active = False
_rtty_tx_active = False  # RTTY TX中はaudio_tx(SPK音声)のaplay再起動を抑止し、再生デバイスを明け渡す
_ft8_tx_aplay_proc: "subprocess.Popen | None" = None

latest_gps = {"lat": 0.0, "lon": 0.0}
latest_rx_pos = {"lat": 0.0, "lon": 0.0, "ts": 0.0, "src": ""}  # v4.12: 受信表示専用の自局位置

# ─── CW bridge subprocess 管理 ───
_cw_bridge_proc = None
_cw_bridge_lock = threading.Lock()
_cw_bridge_port = ""
_cw_bridge_keying = ""       # v5.01: "rts" / "dtr" = PC キーイング、空 = Wifi_Rig_CW Server


def _cw_bridge_cmd(dev: str, keying: str) -> list:
    return [_VENV_PY, _CW_BRIDGE_PY] + (["--mode", "keying", "--line", keying] if keying else []) + [dev]



# ─── ファイル原子書き込みヘルパー (電源即切り対策) ───
def _atomic_write(path: str, content: str):
    """temp ファイルへ書き込み → fsync → rename で原子的にファイルを更新する。
    電源突然遮断時のファイル破損を防ぐ。"""
    import tempfile
    dir_path = os.path.dirname(os.path.abspath(path))
    fd, tmp_path = tempfile.mkstemp(dir=dir_path, suffix=".tmp")
    try:
        with os.fdopen(fd, 'w') as f:
            f.write(content)
            f.flush()
            os.fsync(f.fileno())
        os.replace(tmp_path, path)
    except Exception:
        try:
            os.unlink(tmp_path)
        except Exception:
            pass
        raise

# ─── ffmpeg サブスクライバーパターン ───
# メイン(SPK)とFT8が独立したキューを持ち、同一プロセスの出力をファンアウトする。
# 異なるレート/フィルターは別 _FfmpegMgr インスタンスで管理する。

class _FfmpegMgr:
    """1つの ffmpeg プロセスを管理し、複数サブスクライバーへブロードキャストする。
    購読者がゼロになると idle_stop_sec 秒後に ffmpeg を停止し ALSA を解放する。"""
    def __init__(self, af: str = None, kill_direwolf: bool = False, idle_stop_sec: int = 5,
                 low_latency: bool = False, use_arecord: bool = False):
        self._af = af
        self._kill_direwolf = kill_direwolf
        self._low_latency = low_latency
        self._use_arecord = use_arecord
        self.proc = None
        self._rate = None
        self._device = None
        self._lock = threading.Lock()
        # v4.21: 再入可能ロックにする。_reader がこのロックを握って購読者キューを触っている最中に
        #   GC が走ると、放置された同期ジェネレータ(rtty_rx の gen 等)の finally が同じスレッド上で
        #   実行され unsubscribe() → 同じロック取得で自己デッドロックしていた(実機 py-spy で確認)。
        #   以後 subscribe 待ちのワーカーが 40 本全部詰まり、/rigs まで巻き添えでタイムアウトした。
        self._subs_lock = threading.RLock()
        self._subs: dict = {}
        self._idle_stop_sec = idle_stop_sec
        self._idle_timer = None
        self._mute_until = 0.0
        self.capture_dev_override = ""  # "" = use global _alsa_capture_dev
        # ffmpeg/arecord の stderr 末尾を保持する。専用スレッドで常に読み続けるので、
        # ★ stderr パイプ(64KB)が ALSA xrun 警告などで満杯になり、ffmpeg が書き込みで
        #   ブロックして「生きているが音声を一切出さない」状態になる事故も防ぐ。
        from collections import deque
        self.last_stderr = deque(maxlen=30)

    def subscribe(self, maxsize: int = 32):
        q = _queue.Queue(maxsize=maxsize)
        sid = id(q)
        # v4.21: ロックが取れないまま待ち続けると、呼び出し元のスレッドプールワーカーが永久に塞がる。
        #   数秒で諦めて例外にし、ワーカーを必ず返す(クライアントは再接続すればよい)。
        if not self._subs_lock.acquire(timeout=3.0):
            raise RuntimeError("audio manager busy (subscribe lock timeout)")
        try:
            if self._idle_timer:
                self._idle_timer.cancel()
                self._idle_timer = None
            self._subs[sid] = q
        finally:
            self._subs_lock.release()
        return sid, q

    def unsubscribe(self, sid):
        t = None
        with self._subs_lock:
            self._subs.pop(sid, None)
            if not self._subs and self._idle_stop_sec > 0:
                t = threading.Timer(self._idle_stop_sec, self._idle_stop)
                t.daemon = True
                self._idle_timer = t
        if t is not None:
            t.start()   # スレッド起動はロックの外で(保持時間を最小にする)

    def _idle_stop(self):
        with self._subs_lock:
            if self._subs:
                return
            self._idle_timer = None
        self.stop()

    def mute(self, sec: float):
        self._mute_until = time.time() + sec

    # ---- v4.12: APRS受信タップ(SPK音声配信中もPi上でAPRSをデコードし続ける) ----
    #   配信中のPCMを、標準入力モードの自作デコーダ(KISS 8001)へ流す。購読者(_subs)には
    #   数えないので、配信クライアントが居なくなれば従来どおり取込は止まる。
    #   APRS自作受信が有効かどうかは、別プロセス(8210)が置くフラグファイルで判断する。
    _aprs_tap_proc = None
    _aprs_tap_q = None
    _aprs_tap_check = 0.0
    _aprs_tap_baud = 0      # v4.12: タップで動かしているデコーダのボーレート
    _aprs_tap_kind = None   # v4.12: "own"(自作デコーダ) / "dw"(DireWolf)
    _raw_rate = None        # v4.12: 未加工出力(タップ用)のサンプルレート
    _raw_baud = 1200        # v4.12: 取込開始時のAPRSボーレート(9600なら48kHzで取込む)

    def _aprs_tap_sync(self):
        now = time.time()
        if now - self._aprs_tap_check < 2.0:
            return
        self._aprs_tap_check = now
        kind, fbaud = _aprs_tap_want()
        want = self._kill_direwolf and kind is not None
        p = self._aprs_tap_proc
        alive = p is not None and p.poll() is None
        if want and alive and (fbaud != self._aprs_tap_baud or kind != self._aprs_tap_kind):
            # 方式(自作/DireWolf)かボーレート(1200<->9600)が変わった。9600は48kHz取込が必要なので、
            # 取込が48kHzでなければ次にSPK音声を開き直した時に切り替わる。
            if fbaud == 9600 and int(self._raw_rate or 0) < 38400:
                print("[APRS/tap] 9600bps: reopen SPK audio to capture at 48kHz", flush=True)
            self._aprs_tap_start()
        elif want and not alive:
            self._aprs_tap_start()
        elif not want and alive:
            self._aprs_tap_stop()

    def _aprs_tap_start(self):
        try:
            self._aprs_tap_stop()
            _kill_own_aprs_decoder(arecord_only=True)
            _write_aprs_decoder_file()
            rate = int(self._raw_rate or self._rate or 16000)
            kind, baud = _aprs_tap_want()
            baud = baud or 1200
            self._aprs_tap_baud = baud
            self._aprs_tap_kind = kind
            import sys as _sys
            log = open(str(_HOME_DIR / "aprs_rx.log"), "ab")
            if kind == "dw":
                # ★ 受信方式=DireWolf: SPK配信中は取込デバイスを ffmpeg が持つため、
                #   配信中の未加工PCMを標準入力で受ける direwolf を別に起動する(ADEVICE stdin)。
                modem = 9600 if baud == 9600 else 1200
                conf = (f"ADEVICE stdin null\nARATE {rate}\nACHANNELS 1\nCHANNEL 0\n"
                        f"MODEM {modem}\nKISSPORT {KISS_PORT}\nAGWPORT 8050\n")
                conf_path = str(_HOME_DIR / "direwolf_tap.conf")
                _atomic_write(conf_path, conf)
                subprocess.run(["pkill", "-9", "-x", "direwolf"], capture_output=True)
                time.sleep(0.2)
                p = subprocess.Popen(["direwolf", "-c", conf_path, "-t", "0"],
                                     stdin=subprocess.PIPE, stdout=log, stderr=subprocess.STDOUT,
                                     start_new_session=True)
            else:
                p = subprocess.Popen([_sys.executable, str(_APRS_DECODER_PATH), "--kiss-port", str(OWN_KISS_PORT),
                                      "--stdin", "--rate", str(rate), "--baud", str(baud)],
                                     stdin=subprocess.PIPE, stdout=log, stderr=subprocess.STDOUT,
                                     start_new_session=True)
            q = _queue.Queue(maxsize=64)
            self._aprs_tap_q = q
            self._aprs_tap_proc = p

            def _pump():
                try:
                    while p.poll() is None and self._aprs_tap_proc is p:
                        try:
                            data = q.get(timeout=1.0)
                        except _queue.Empty:
                            continue
                        p.stdin.write(data)
                        p.stdin.flush()
                except Exception as e:
                    print(f"[APRS/tap] pump stopped: {e}", flush=True)
            threading.Thread(target=_pump, daemon=True).start()
            print(f"[APRS/tap] {'direwolf' if kind == 'dw' else 'decoder'} on audio stream rate={rate} baud={baud} pid={p.pid}", flush=True)
        except Exception as e:
            print(f"[APRS/tap] start failed: {e}", flush=True)

    def _raw_reader(self, proc, fd):
        """未加工音声(2本目の出力)を読み、APRSタップへ渡す。タップが無い時も読み捨てて
        ffmpeg がパイプ満杯で止まらないようにする。"""
        try:
            while True:
                data = os.read(fd, 4096)
                if not data:
                    break
                self._aprs_tap_sync()
                tq = self._aprs_tap_q
                if tq is not None:
                    try:
                        tq.put_nowait(data)
                    except _queue.Full:
                        pass
        except Exception:
            pass
        finally:
            try:
                os.close(fd)
            except Exception:
                pass

    def _aprs_tap_stop(self):
        p = self._aprs_tap_proc
        self._aprs_tap_proc = None
        self._aprs_tap_q = None
        if p is not None and p.poll() is None:
            try:
                p.kill()
            except Exception:
                pass

    def stop(self):
        self._aprs_tap_stop()
        with self._lock:
            p = self.proc
            if p and p.poll() is None:
                try:
                    os.killpg(os.getpgid(p.pid), signal.SIGTERM)
                    try:
                        p.wait(timeout=0.5)
                    except subprocess.TimeoutExpired:
                        os.killpg(os.getpgid(p.pid), signal.SIGKILL)
                        p.wait(timeout=0.5)
                except Exception:
                    pass
            self.proc = None
            self._rate = None
            self._device = None

    def _active_capture_dev(self):
        return _resolve_alsa_dev(self.capture_dev_override if self.capture_dev_override else _alsa_capture_dev)

    def ensure(self, rate: str):
        # Pick up a device selection made in the other api.py process (see _load_alsa_devices).
        _load_alsa_devices()
        with self._lock:
            dev = self._active_capture_dev()
            if (self.proc and self.proc.poll() is None
                    and self._rate == rate
                    and self._device == dev):
                return self.proc
            return self._start(rate)

    def _start(self, rate: str):
        dev = self._active_capture_dev()
        self.last_stderr.clear()
        old = self.proc
        if old and old.poll() is None:
            try:
                os.killpg(os.getpgid(old.pid), signal.SIGTERM)
                try:
                    old.wait(timeout=0.5)
                except subprocess.TimeoutExpired:
                    os.killpg(os.getpgid(old.pid), signal.SIGKILL)
                    old.wait(timeout=0.5)
            except Exception:
                pass
        if self._kill_direwolf and not _direwolf_tx_only():
            subprocess.run(["pkill", "-9", "direwolf"], capture_output=True)
            time.sleep(0.05)
        # ★ v4.12: 自作APRS受信デコーダ(arecordで取込)は direwolf と同じく取込デバイスを
        #   掴むので、音声取込(SPK/FT8)を始める時は必ず止める。音声取込が終われば
        #   _aprs_own_watchdog が自動で受信を再開する。SPK音声の配信中は、配信中のPCMを
        #   デコーダへ流す「タップ」(_aprs_tap_*)で受信デコードを続ける。
        _kill_own_aprs_decoder(arecord_only=True)
        if self._use_arecord:
            # arecord | sox パイプライン
            # ffmpegより起動が速い (Pi Zero: ~0.2s vs ~1s)
            # soxでvolume=8.0相当の音量増幅を維持
            # 要: sudo apt-get install sox
            import re as _re
            if "'" in dev:
                raise ValueError(f"Invalid ALSA device name (contains single quote): {dev!r}")
            m = _re.search(r'volume=(\d+(?:\.\d+)?)', self._af or '')
            vol_f = float(m.group(1)) if m else 1.0
            vol_f = max(0.01, min(vol_f, 32.0))
            vol = f"{vol_f:.4g}"
            cmd_str = (f"arecord -D '{dev}' -f S16_LE -r {rate} -c 1 -t raw | "
                       f"sox -t raw -r {rate} -e signed -b 16 -c 1 - "
                       f"-t raw -r {rate} -e signed -b 16 -c 1 - vol {vol}")
            proc = subprocess.Popen(cmd_str, shell=True, stdout=subprocess.PIPE,
                                    stderr=subprocess.PIPE, start_new_session=True)
            self.proc = proc
            self._rate = rate
            self._device = dev
            threading.Thread(target=self._reader, args=(proc,), daemon=True).start()
            threading.Thread(target=self._stderr_reader, args=(proc,), daemon=True).start()
            return proc
        tqs = "64" if self._low_latency else "512"
        raw_r = None
        if self._kill_direwolf:
            # ★ v4.12: SPK用(メイン)の取込では、聞く音(フィルター/NR/コンプレッサー適用)とは別に
            #   未加工の音声をもう1本出力し、APRSデコーダ(タップ)へ渡す。afftdn(NR)や
            #   acompressor を通すとAFSKのマーク/スペースが崩れて復号できないため。
            raw_r, raw_w = os.pipe()
            chain = (self._af + ",") if self._af else ""
            # ★ v4.12: APRS 9600bps(G3RUH)は48kHzが必要。その時だけ48kHzで取り込み、
            #   聞く音(メイン)は aresample で元のレートへ戻す。
            self._raw_baud = _aprs_tap_want()[1] or 1200
            cap_rate = rate
            if self._raw_baud == 9600 and int(rate) < 38400:
                cap_rate = "48000"
                chain = f"aresample={rate}," + chain
            self._raw_rate = int(cap_rate)
            fc = f"[0:a]asplit=2[m][r];[m]{chain}anull[mo]"
            cmd = [
                "ffmpeg", "-nostdin", "-nostats", "-f", "alsa", "-thread_queue_size", tqs,
                "-ar", cap_rate, "-i", dev, "-filter_complex", fc,
                "-map", "[mo]", "-ac", "1", "-f", "s16le", "-acodec", "pcm_s16le",
                "-flush_packets", "1", "pipe:1",
                "-map", "[r]", "-ac", "1", "-f", "s16le", "-acodec", "pcm_s16le",
                "-flush_packets", "1", f"pipe:{raw_w}",
            ]
            proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                    start_new_session=True, pass_fds=(raw_w,))
            os.close(raw_w)
        else:
            cmd = [
                "ffmpeg", "-f", "alsa", "-thread_queue_size", tqs,
                "-ar", rate, "-i", dev, "-ac", "1",
            ]
            if self._af:
                cmd += ["-af", self._af]
            extra = ["-fflags", "+nobuffer"] if self._low_latency else []
            cmd += extra + [
                "-f", "s16le", "-acodec", "pcm_s16le",
                "-nostdin", "-vn", "-sn", "-dn", "-map", "0:a",
                "-flush_packets", "1", "-nostats", "pipe:1"
            ]
            proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                    start_new_session=True)
        self.proc = proc
        self._rate = rate
        self._device = dev
        if raw_r is not None:
            threading.Thread(target=self._raw_reader, args=(proc, raw_r), daemon=True).start()
        threading.Thread(target=self._reader, args=(proc,), daemon=True).start()
        threading.Thread(target=self._stderr_reader, args=(proc,), daemon=True).start()
        return proc

    def _stderr_reader(self, proc):
        """stderr を行単位で読み捨てつつ末尾を last_stderr に残す(診断用)。"""
        try:
            for line in iter(proc.stderr.readline, b""):
                s = line.decode(errors="replace").rstrip()
                if s:
                    self.last_stderr.append(s)
        except Exception:
            pass

    def stderr_tail(self, n: int = 5) -> str:
        return " | ".join(list(self.last_stderr)[-n:])

    def _reader(self, proc):
        fd = proc.stdout.fileno() if self._low_latency else None
        chunk = 512 if self._low_latency else 4096
        while proc.poll() is None:
            try:
                r, _, _ = select.select([proc.stdout], [], [], 0.1)
                if r:
                    data = os.read(fd, chunk) if fd is not None else proc.stdout.read(chunk)
                    if not data:
                        break
                    # v4.21: ロックの中では購読者一覧のコピーだけ取り、キュー操作はロックの外で行う。
                    #   (キュー操作中に GC 経由でジェネレータの finally → unsubscribe が走っても詰まらない)
                    with self._subs_lock:
                        subs = list(self._subs.values())
                    out = bytes(len(data)) if time.time() < self._mute_until else data
                    for q in subs:
                        while q.full():
                            try:
                                q.get_nowait()
                            except _queue.Empty:
                                break
                        try:
                            q.put_nowait(out)
                        except _queue.Full:
                            pass
            except Exception:
                break

# ── ノイズリダクション設定 ──────────────────────────────────
_noise_reduction_level = 0  # v5.04: Pi 側の NR は廃止(常に0)
_cw_decode_active = False    # True時はafftdnをスキップしバンドパスのみ適用（CWタイミング保護）
_cw_nr_narrow = False        # CWデコード中のNR ON。afftdnの代わりにCWピッチ周辺の狭帯域BPFを使う
                             # (biquad2段でCPUほぼゼロ=単コアPiでも音切れしない。v3.34で追加)
_cw_nr_center = 0            # 狭帯域BPFの中心周波数[Hz]。アプリが復号中のトーン(ch0)を送る。0=既定650

def _build_rx_af(level: int) -> str:
    # volume=10.0 (+20 dB) clipped the stream continuously. Measured on the IC-705 at idle:
    # RMS -8 dBFS with full-scale peaks and 100-240 samples per 0.5 s pinned to the rail, in
    # every window of a 30 s capture. The rig's own level is about -28 dBFS, which is normal,
    # so the whole 20 dB was headroom the chain did not have. Clipping turns the RTTY tones
    # into square waves and destroys the mark/space discrimination the decoder depends on,
    # which is why receive was poor while transmit measured clean.
    #
    # +6 dB keeps some boost for listening and measured 11-18 dB of headroom with no clipped
    # samples on either rig. Playback loudness is the phone's job, not this chain's.
    #
    # No limiter. An `alimiter` was tried here and made decoding worse: ffmpeg's alimiter
    # enables automatic level correction by default, so it applies a time-varying gain. Any
    # dynamic gain in front of a modem is harmful, because the decoder compares the mark and
    # space tone powers against each other and against a noise estimate, and a moving gain
    # pumps all three. It also costs CPU the single-core Pi does not have: with the limiter in
    # the chain, 32 kHz capture truncated after a second or two, while 16 kHz stayed solid.
    # Protect the headroom with fixed gain only.
    # lowpass=3400: 8kHzサンプリング時の全二重ハウリング対策。帯域端(3400-4000Hz)を落として
    #   ループ利得を下げる。RTTY(2125/2295)/CW/SSB/FT8 はすべて3400以下なので実用上無害。
    base = "highpass=f=300,lowpass=f=3400,volume=2.0"
    # CWデコード中: ダイナミック圧縮で弱い信号を持ち上げる
    enhance = ",acompressor=threshold=-20dB:ratio=3:attack=5:release=50"
    # CWデコード中: afftdnはキーON/OFFのトランジェントを遅延させCWタイミングを歪めるので使わない。
    # SPKのNRレベルに依らず常にこの経路(afftdn無し)を通す=単コアPiでも音切れしない。
    #   NR OFF: baseのhighpass300/lowpass3400がバンドパスNRとして機能(従来通りの広帯域)。
    #   NR ON (_cw_nr_narrow): CWピッチ周辺の狭帯域BPF(400-1000Hz)に差し替えてS/Nを上げる。
    #     biquad2段でCPUほぼゼロ、afftdnのような音切れ・タイミング歪みが無い。(v3.34)
    if _cw_decode_active:
        if _cw_nr_narrow:
            # CWピッチ(アプリがch0トーンを送る)を中心に、2段カスケードのバンドパスで鋭く絞る。
            # 単段biquadはスカートが緩い(~12dB/oct)ので2段重ねて帯域外ノイズを強く落とす。
            # volumeは帯域通過の減衰を補償(acompressorが後段で過大を抑える)。中心未指定は650Hz。
            c = _cw_nr_center if _cw_nr_center and _cw_nr_center > 0 else 650
            c = max(250, min(1500, int(c)))
            # 強めのNR: 3段カスケード・幅90Hz(実効~55Hz)でスカートを急峻化し帯域外ノイズを強く除去。
            # リグRX(例:200Hz)の内側をさらに絞る。高速CW(30wpm+)ではキーイングが鈍る場合あり。
            # volumeは帯域制限による音量低下を補償(acompressorが後段で過大を抑える)。
            w = 90
            bp = f"bandpass=f={c}:width_type=h:w={w}"
            narrow = f"{bp},{bp},{bp},volume=3.0"
            return narrow + enhance
        return base + enhance
    # v5.04: Pi 側の NR(afftdn)は廃止。NR はリグ本体のものを使う(/radio/rig_nr)
    return base

# メイン音声: SPK用フィルター+音量ブースト、direwolf停止あり
_mgr_rx  = _FfmpegMgr(af=_build_rx_af(0), kill_direwolf=True)
# FT8音声: arecord|sox パイプライン（ffmpegより起動が速い: ~0.2s vs ~1.5s）
# 全二重失敗でarecordが死んでも ~200ms で復旧できる
_mgr_sub = _FfmpegMgr(af="volume=8.0", kill_direwolf=False, idle_stop_sec=0, low_latency=True, use_arecord=True)

KISS_HOST = "127.0.0.1"
KISS_PORT = 8001
OWN_KISS_PORT = 8002  # v4.12: 自作デコーダの受信KISS。DireWolf(送信, 8001)と同時に動かせるよう別ポート


def _direwolf_tx_only() -> bool:
    """direwolf.conf の入力が null (送信専用) なら True。取込デバイスを使わないので音声配信で止める必要が無い。"""
    try:
        for ln in (_HOME_DIR / "direwolf.conf").read_text().splitlines():
            if ln.startswith("ADEVICE "):
                return ln.split()[1] == "null"
    except Exception:
        pass
    return False


def _aprs_rx_port() -> int:
    """受信監視(KISSクライアント)の接続先。自作デコーダ使用中は 8002、それ以外は direwolf の 8001。"""
    return OWN_KISS_PORT if os.path.exists(str(_APRS_OWN_FLAG)) else KISS_PORT


def _tx_conf_for_rx_mode(conf: str) -> str:
    """DireWolf送信用confの ADEVICE を受信方式に合わせる。
    受信=Own の時は direwolf の入力を null にして(送信専用)、取込デバイスを自作デコーダに渡す。"""
    lines = conf.split("\n")
    for i, ln in enumerate(lines):
        if ln.startswith("ADEVICE "):
            parts = ln.split()
            out_dev = parts[-1]
            lines[i] = (f"ADEVICE null {out_dev}" if aprs_rx_decoder == "own"
                        else f"ADEVICE {out_dev} {out_dev}")
            break
    return "\n".join(lines)


class GPSData(BaseModel):
    lat: float
    lon: float
    src: str = "app"   # v4.12: 送信元 (android / ios / m5 / app)


class AprsConfig(BaseModel):
    callsign: str
    ssid: int
    path: str
    interval: int
    freq: float
    baud: int
    use_gps: bool
    manual_lat: float
    manual_lon: float
    symbol: str
    comment: str = ""
    destination: str
    sound_device: str
    rig_id: str
    cat_device: str
    use_rig_modem: bool = False  # true: FTX-1内蔵APRSモデム(CAT) / false: DireWolf(Pi)
    modem_sel: int = 2  # 1:AUTO 2:MAIN 3:SUB (use_rig_modem時のみ意味を持つ)
    enabled: bool = True  # APRS機能そのもののON/OFF(M5のAPRS Enabledトグル)。
                           # falseの間は受信デコード用direwolfも止める。
    heard_suppress_sec: int = 600  # 同一局の受信通知を再度出すまでの最短間隔(秒)
    rx_decoder: str = ""  # v4.12: 受信デコード方式 own(自作)/direwolf/off。空なら現在の設定のまま


class AprsStart(BaseModel):
    freq: float
    interval: int


def _ts() -> str:
    return datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S.%f")[:-3]

def _rigctl_log(tag: str, cmd: str, raw: str):
    ts = _ts()
    # PTT変化は目立つよう [PTT] タグを追加
    c = cmd.strip()
    if c in ("T 0", "T 1"):
        state = "ON" if c == "T 1" else "OFF"
        print(f"[{ts}] *** [PTT {state}] {tag} cmd='{c}' -> '{raw[:60]}'", flush=True)
    elif c == "t":
        # PTT問い合わせは詳細ログ抑制（毎秒呼ばれるため）
        pass
    else:
        print(f"[{ts}] [{tag}] '{c}' -> '{raw[:60]}'", flush=True)


def rigctl_cmd(cmd: str) -> str:
    if cmd.strip() == "T 1":
        _mod_before_ptt()   # v5.01: 送信前に変調入力を MIC+USB にしておく
    with rig_lock:
        s = None
        try:
            s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
            s.settimeout(2.0)
            s.connect(("localhost", 4532))
            s.sendall((cmd + "\n").encode())
            data = s.recv(4096)
            raw = data.decode(errors="replace").strip()
            _rigctl_log("rigctl", cmd, raw)
            return raw
        except socket.timeout:
            print(f"[{_ts()}] [rigctl] timeout: '{cmd}'", flush=True)
            return ""
        except Exception as e:
            print(f"[{_ts()}] [rigctl] error '{cmd}': {e}", flush=True)
            return ""
        finally:
            if s:
                try:
                    s.close()
                except Exception:
                    pass


def rigctl_cmd_priority(cmd: str) -> str:
    if cmd.strip() == "T 1":
        _mod_before_ptt()   # v5.01
    s = None
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        s.settimeout(2.0)
        s.connect(("localhost", 4532))
        s.sendall((cmd + "\n").encode())
        data = s.recv(4096)
        raw = data.decode(errors="replace").strip()
        _rigctl_log("rigctl_prio", cmd, raw)
        return raw
    except socket.timeout:
        print(f"[{_ts()}] [rigctl_prio] timeout: '{cmd}'", flush=True)
        return ""
    except Exception as e:
        print(f"[{_ts()}] [rigctl_prio] error '{cmd}': {e}", flush=True)
        return ""
    finally:
        if s:
            try:
                s.close()
            except Exception:
                pass


def _rig_send_no_reply(cmd: str) -> str:
    """Yaesu新CAT(FTX-1/FT-991等)の応答を返さないSETコマンド専用("w XX;" 形式で渡す)。
    ★ "w XX;" のまま送ると rigctld は無線機の応答を";"までタイムアウト(約2秒)待ち続け、
      その間 rigctld が塞がる。クライアント側で早めに切断しても rigctld 内では処理が続き、
      次のコマンドは別接続(別スレッド)で順番待ちになるため実行順が入れ替わることがあった
      (FR00→VS→FR01 の順序崩れや、poll_rig のタイムアウト連発→rigctld自動再起動)。
      そこで "W XX; 0"(受信0バイト)に変換して送る。Hamlib 4.7.2 の send_cmd は受信バイト数0
      なら読み取りをせず即座に応答するため、1コマンドごとに完了を待ってから次を送れる
      (FTX-1 の APRS 設定で実機確認済み)。"""
    if cmd.startswith("w ") and cmd.rstrip().endswith(";"):
        cmd = "W " + cmd[2:].strip() + " 0"
    s = None
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        s.settimeout(1.0)
        s.connect(("localhost", 4532))
        s.sendall((cmd + "\n").encode())
        try:
            data = s.recv(4096)
            raw = data.decode(errors="replace").strip()
        except socket.timeout:
            raw = ""
        _rigctl_log("rig_fast", cmd, raw)
        return raw
    except Exception as e:
        print(f"[{_ts()}] [rig_fast] error '{cmd}': {e}", flush=True)
        return ""
    finally:
        if s:
            try:
                s.close()
            except Exception:
                pass


def _rig_get_vfo_freq(vfo_cmd: str):
    """MAIN(FA)/SUB(FB)VFOの周波数を素のCATクエリ(パラメータなし)で直接取得する。
    実機で確認: "w FA;"/"w FB;"(問い合わせ)は"FA432680000;"のように応答が返る
    (パラメータ付きのSET形"w FAnnnnnnnnn;"は無応答なのと対照的、_rig_send_no_reply参照)。
    HamlibのVFO抽象化("f"コマンド)はMain/Sub機でraw VS切替後の実際の動作VFOを
    追従しないため(常にMain側の周波数を返す)、mainsub機種ではこちらを使う。"""
    s = None
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        s.settimeout(1.0)
        s.connect(("localhost", 4532))
        s.sendall(f"w {vfo_cmd};\n".encode())
        # ★ 実機の応答が複数回のTCP書き込みに分かれて届くことがあり、recv()を1回だけ
        #   呼ぶと最初の空/断片データしか拾えず無反応に見えることがあった。応答の終端
        #   ";"が現れるか1秒のデッドラインまで、受信バッファに読み溜める。
        buf = b""
        deadline = time.time() + 1.0
        while time.time() < deadline:
            try:
                chunk = s.recv(4096)
            except socket.timeout:
                break
            if not chunk:
                break
            buf += chunk
            if b";" in buf:
                break
        raw = buf.decode(errors="replace").strip()
        if raw.startswith(vfo_cmd):
            digits = raw[len(vfo_cmd):].split(";")[0].strip()
            if digits.isdigit():
                return int(digits)
        else:
            print(f"[{_ts()}] [rig_get_freq] unexpected reply for '{vfo_cmd}': '{raw}'", flush=True)
    except Exception as e:
        print(f"[{_ts()}] [rig_get_freq] error '{vfo_cmd}': {e}", flush=True)
    finally:
        if s:
            try:
                s.close()
            except Exception:
                pass
    return None


def _rig_query_raw(cmd: str) -> str:
    """Yaesu新CATの問い合わせ("VS;" "FR;" 等)の生応答を返す(失敗時は "")。"""
    s = None
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        s.settimeout(1.0)
        s.connect(("localhost", 4532))
        s.sendall(f"w {cmd};\n".encode())
        buf = b""
        deadline = time.time() + 1.0
        while time.time() < deadline:
            try:
                chunk = s.recv(4096)
            except socket.timeout:
                break
            if not chunk:
                break
            buf += chunk
            if b";" in buf:
                break
        return buf.decode(errors="replace").strip()
    except Exception as e:
        print(f"[{_ts()}] [rig_query] error '{cmd}': {e}", flush=True)
        return ""
    finally:
        if s:
            try:
                s.close()
            except Exception:
                pass


def _sync_cycle_idx_from_rig() -> bool:
    """v4.20: Main/Sub機の「どちら側を操作中か」をリグ本体から読み直して rig_cycle_idx に反映する。
    接続直後は rig_cycle_idx=0(Main)と仮定していたため、リグ側がSub操作(VS1)のままだと
    アプリはMain表示なのに周波数/モードがSubへ行く・表示がずれる問題があった(実機で確認)。
      VS1           → 2 (S/M: Sub操作)
      VS0 + FR00    → 1 (M/S: デュアル表示・Main操作)
      VS0 + FR01    → 0 (Main シングル)
    読めなかった時は変更しない。VFOトグル処理中は触らない。"""
    global rig_cycle_idx
    if rig_vfo_mode != "mainsub" or vfo_toggle_lock.locked():
        return False
    with rig_lock:
        vs = _rig_query_raw("VS")
        fr = _rig_query_raw("FR")
    if vs.startswith("VS1"):
        idx = 2
    elif vs.startswith("VS0"):
        if fr.startswith("FR00"):
            idx = 1
        elif fr.startswith("FR01"):
            idx = 0
        else:
            idx = 0 if rig_cycle_idx == 2 else rig_cycle_idx
    else:
        return False
    if idx != rig_cycle_idx:
        print(f"[{_ts()}] [vfo_sync] rig reports {vs} {fr} -> {_VFO_CYCLE_LABELS[idx]} (was {_VFO_CYCLE_LABELS[rig_cycle_idx]})", flush=True)
        rig_cycle_idx = idx
    if fr[:4] in ("FR00", "FR01"):
        _yaesu_show_side(1 if fr[3] == "0" else 0)     # v5.02: 読めた時だけ DW ボタンを出す。1回の読み損ねでは変えない
    elif radio_cache.get("dualwatch", -1) >= 0:
        _yaesu_show_side(radio_cache["dualwatch"])
    return True


def rigctl_alive() -> bool:
    try:
        s = socket.socket()
        s.settimeout(0.5)
        s.connect(("localhost", 4532))
        s.close()
        return True
    except Exception:
        return False


_IC7110_LOCAL_MODEL = 3711     # install_hamlib.sh / setup_fastapi_radio.sh が Hamlib に足す IC-7110 の機種番号


def _hamlib_model(model):
    """rigctld に渡す機種番号。自作の IC-7110 (3711) を選んで保存している人が、本家対応済みの Hamlib に
    上げると番号が変わるので、その時は一覧の "IC-7110" の番号に読み替える。他の機種はそのまま。"""
    if str(model) != str(_IC7110_LOCAL_MODEL):
        return model
    try:
        r = subprocess.run([_hamlib_bin("rigctl"), "-l"], capture_output=True, text=True, timeout=10)
        ids = [l.split()[0] for l in r.stdout.splitlines() if " IC-7110 " in l and l.split()[0].isdigit()]
        if ids and str(model) not in ids:
            print(f"[rigctld] IC-7110: model {model} -> {ids[0]} (supported by this Hamlib)", flush=True)
            return int(ids[0])
        if not ids:
            print("[rigctld] IC-7110 is not in this Hamlib - run Update Hamlib", flush=True)
    except Exception as e:
        print(f"[rigctld] IC-7110 lookup: {e}", flush=True)
    return model


def _wait_usb_device(dev: str, timeout: float = 5.0) -> bool:
    """Wait for /dev/{dev} to appear after USB re-enumeration."""
    path = f"/dev/{dev}"
    if os.path.exists(path):
        return True
    subprocess.run(["sudo", "udevadm", "trigger", "--action=add"], capture_output=True)
    deadline = time.time() + timeout
    while time.time() < deadline:
        time.sleep(0.3)
        if os.path.exists(path):
            return True
    return False


# ★ Pi側で機種を見てRTS/DTR→RIGへ自動変換するのはやめた。M5のPTT設定画面で
#   ユーザーが選んだ方式(RTS/DTR/RIG)をそのまま使う(Android版と同じ設計)。
#   IC-705等でRTS/DTRのUSBオーディオリセット問題を避けたい場合は、ユーザー側で
#   明示的に"RIG"を選んでもらう。
def _resolve_ptt_type(model: int, cat: str, ptt_type: str) -> str:
    return (ptt_type or "RTS").upper()


def _trigger_rigctld_restart(*args, **kwargs) -> bool:
    """start_rigctldをバックグラウンドスレッドで起動する。
    poll_rigのタイムアウト検知・PTT ON失敗・音声USBリセット検知など複数箇所から
    ほぼ同時に再起動要求が来ることがある(PTT連打時にrigctld再起動の最中に次の
    PTTが来る等)。呼び出し側の"not _rigctld_restarting"チェックだけではcheck-
    then-actの間に競合し、複数のstart_rigctldが同時に走って共倒れする恐れが
    あるため、ロックで排他し2つ目以降は何もせず即falseを返す(既に走っている
    再起動が完了すれば全員の状況は改善するので無視して問題ない)。"""
    if not _rigctld_restart_lock.acquire(blocking=False):
        return False

    def _run():
        try:
            start_rigctld(*args, **kwargs)
        finally:
            _rigctld_restart_lock.release()

    threading.Thread(target=_run, daemon=True).start()
    return True


# シリアルデバイス名の許可パターン。ttyUSB0 / ttyACM0 / serial0 のような
# 英数字のみを許可し、"../" や絶対パスでの指定(パストラバーサル)を弾く。
# /dev/ プレフィックスは呼び出し側で付与するため、ここでは basename のみ検証する。
_DEV_NAME_RE = re.compile(r'^[A-Za-z0-9_]+$')
# by-id 安定パス(serial/by-id/<name>)。<name> は英数と _ . : + - のみ(スラッシュ不可＝
# 追加のパス要素を作れずトラバーサル不可)。実在するシンボリックリンクのみ受理する。
_BYID_RE = re.compile(r'^serial/by-id/[A-Za-z0-9_.:+-]+$')


def _validate_dev_name(name: str, field: str = "device") -> str:
    """CATやPTTのデバイス名を検証して返す。basename(ttyUSB0 等)に加え、再起動でも
    不変な by-id パス(serial/by-id/...)も許可する。NONE/空文字はそのまま通す(PTTなしを許容)。
    不正ならHTTP 400で拒否する。"""
    n = (name or "").strip()
    if n == "" or n.upper() == "NONE":
        return n
    # 呼び出し側が /dev/ を付けてくるケースも許容しつつ検証する
    base = n[len("/dev/"):] if n.startswith("/dev/") else n
    # by-id 安定パス: 実在する /dev/serial/by-id/<name> シンボリックリンクのみ受理
    if _BYID_RE.match(base):
        if os.path.islink(os.path.join("/dev", base)):
            return base
        raise HTTPException(status_code=400, detail=f"{field} by-id not found")
    if not _DEV_NAME_RE.match(base):
        raise HTTPException(status_code=400, detail=f"invalid {field} name")
    return base


def _hamlib_bin(name: str) -> str:
    """rigctl / rigctld の絶対パスを解決する。fastapi サービスの PATH が空でも確実に見つかるよう
    ~/.local/bin → /usr/local/bin → /usr/bin → PATH の順で探す。未導入(ビルド中)なら bare 名を返す。"""
    import shutil as _sh
    for _p in (os.path.join(os.path.expanduser("~"), ".local", "bin", name),
               f"/usr/local/bin/{name}", f"/usr/bin/{name}"):
        if os.path.isfile(_p):
            return _p
    return _sh.which(name) or name


# v4.21: start_rigctld は /radio/open・自動再接続・poll_rig のタイムアウト検知など複数のスレッドから
#   直接呼ばれる。同時に2本走ると、片方が rigctld_process=None にした直後にもう片方が
#   rigctld_process.poll() を呼んで AttributeError で落ち、rigctld が起動しないまま残る
#   (FT-991 で Update Pi 後に周波数が読めなくなった原因)。呼び出しを直列化する。
_start_rigctld_serial = threading.RLock()


def start_rigctld(model, cat, baud, ptt="", ptt_type="RTS", release_ptt=True):
    with _start_rigctld_serial:
        return _start_rigctld_body(model, cat, baud, ptt, ptt_type, release_ptt)


def _start_rigctld_body(model, cat, baud, ptt="", ptt_type="RTS", release_ptt=True):
    global rigctld_process, _rigctld_restarting, last_rig_ok
    _rigctld_restarting = True
    # 1. 追跡しているプロセス参照を graceful に停止
    if rigctld_process and rigctld_process.poll() is None:
        try:
            rigctld_process.terminate()
            rigctld_process.wait(timeout=3)
        except subprocess.TimeoutExpired:
            rigctld_process.kill()
            rigctld_process.wait(timeout=2)
        except Exception:
            pass
    rigctld_process = None
    # 2. 孤立プロセスを SIGTERM で掃討してから SIGKILL で確実に終了
    subprocess.run(["pkill", "-TERM", "-f", "rigctld"], capture_output=True)
    # 3. ポート 4532 が解放されるまで最大 5 秒待機
    deadline = time.time() + 5.0
    while time.time() < deadline:
        try:
            s = socket.socket()
            s.settimeout(0.2)
            s.connect(("localhost", 4532))
            s.close()
            time.sleep(0.2)  # まだ bind されている — 待機継続
        except Exception:
            break  # 接続拒否 = ポート解放済み
    # 4. 残存プロセスを SIGKILL で強制終了
    subprocess.run(["pkill", "-KILL", "-f", "rigctld"], capture_output=True)
    time.sleep(0.2)
    # 5. CATデバイスが存在するか確認。USB断線後の再列挙を待つ
    if not _wait_usb_device(cat, timeout=5.0):
        print(f"[{_ts()}] [rigctld] WARNING: /dev/{cat} not found after 5s", flush=True)
    # 6. 新しい rigctld を起動（nice +10 で uvicorn より低優先度に設定）
    _rigctld_bin = _hamlib_bin("rigctld")
    # -T 127.0.0.1: rigctld のTCP待ち受けをループバックに限定する。
    # 指定しないと 0.0.0.0(全インターフェース)で待ち受け、FastAPIのAPI Key認証を
    # バイパスしてLAN上の誰でもポート4532経由で直接無線機を操作できてしまう。
    # api.py からの接続は常に localhost:4532 のため実害なく制限できる。
    cmd = ["nice", "-n", "10", _rigctld_bin, "-m", str(_hamlib_model(model)), "-r", f"/dev/{cat}", "-s", str(baud), "-T", "127.0.0.1", "-t", "4532"]
    # モデル別 stop_bits: FTX-1(1051) はデフォルト(1)を明示指定
    _stop_bits = {1051: 1}
    if model in _stop_bits:
        cmd += ["-C", f"stop_bits={_stop_bits[model]}"]
    effective_ptt_type = _resolve_ptt_type(model, cat, ptt_type)
    if effective_ptt_type != ptt_type.upper():
        print(f"[rigctld] using -P {effective_ptt_type} instead of -P {ptt_type.upper()}", flush=True)
    if ptt and ptt.upper() != "NONE":
        cmd += ["-p", f"/dev/{ptt}", "-P", effective_ptt_type]
    print(f"starting rigctld: {' '.join(cmd)}")
    rigctld_process = subprocess.Popen(cmd, stderr=subprocess.PIPE)
    # Phase 1: ポート 4532 が TCP 接続を受け付けるまで待つ。
    _alive_deadline = time.time() + 5.0
    _port_ready = False
    while time.time() < _alive_deadline:
        if rigctld_process.poll() is not None:
            err = rigctld_process.stderr.read().decode(errors="replace")
            print(f"rigctld exited early: {err.strip()}", flush=True)
            break
        if rigctl_alive():
            print(f"rigctld port open pid={rigctld_process.pid}", flush=True)
            _port_ready = True
            break
        time.sleep(0.2)
    else:
        print(f"rigctld port-open timeout (5s): pid={rigctld_process.pid if rigctld_process else '?'}", flush=True)
    # Phase 2: rigctld が実際にコマンドに応答するまで待つ。
    # ポートが開いただけでは CAT 接続確立前にクラッシュすることがある。
    # その短い窓で _rigctld_restarting = False にすると poll_rig のストリークが
    # 即座に溜まり再起動ループが発生する。応答確認後にのみ False にする。
    if _port_ready and rigctld_process and rigctld_process.poll() is None:
        _resp_deadline = time.time() + 6.0
        while time.time() < _resp_deadline:
            if rigctld_process.poll() is not None:
                err = rigctld_process.stderr.read().decode(errors="replace")
                print(f"rigctld exited during CAT init: {err.strip()}", flush=True)
                break
            _rs = None
            try:
                _rs = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
                _rs.settimeout(2.0)
                _rs.connect(("localhost", 4532))
                _rs.sendall(b"t\n")
                _resp = _rs.recv(4096).decode(errors="replace").strip()
                if _resp:
                    print(f"rigctld running pid={rigctld_process.pid} (t='{_resp}')", flush=True)
                    # 起動確認でリグから正常応答(数値)が取れたら、poll_rigを待たずに通信OKとする
                    if _resp.split()[0].isdigit():
                        last_rig_ok = time.time()
                    break
            except Exception:
                pass
            finally:
                try:
                    if _rs:
                        _rs.close()
                except Exception:
                    pass
            time.sleep(0.3)
        else:
            print(f"rigctld CAT-ready timeout (6s): pid={rigctld_process.pid if rigctld_process else '?'}", flush=True)
    # Hamlib RIG/RTS PTT modes can accidentally assert PTT during rig_open() initialization.
    # Explicitly release PTT and reset TX state after every rigctld start.
    # release_ptt=False skips this during audio TX recovery (IC-705 stays in TX mode after USB reset).
    if release_ptt:
        radio_cache["tx"] = False
        global last_ptt_state
        if last_ptt_state == 0:
            # アクティブなTXなし: T 0 を送って RTS などの誤アサートを解除する。
            # -P RTS 使用時: rig_open() でシリアルポートが開く際に RTS が一瞬
            # HIGH になることがある。即座に T 0 で LOW に戻す。
            # last_ptt_state==1 のとき(Androidがリトライして T 1 を送信中)は
            # T 0 を送ってはいけない — アクティブな送信を中断してしまう。
            time.sleep(0.3)
            try:
                result = rigctl_cmd_priority("T 0")
                print(f"[{_ts()}] [start_rigctld] PTT release: T 0 -> '{result}'", flush=True)
            except Exception as e:
                print(f"[{_ts()}] [start_rigctld] PTT release failed: {e}", flush=True)
        else:
            print(f"[{_ts()}] [start_rigctld] PTT release skipped (TX active, last_ptt_state=1)", flush=True)
        last_ptt_state = 0
    global _timeout_streak
    _timeout_streak = 0  # リスタート中に積み増したカウントをリセット
    _rigctld_restarting = False


def _dump_caps_text(timeout_total: float = 3.0) -> str:
    """rigctldに\\dump_capsを送り、応答が止まる(=送り終わり)まで読み続けて返す。
    通常のコマンドと違い応答が複数行/不定長のため、専用の読み取りループにしている。"""
    s = None
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        s.settimeout(1.0)
        s.connect(("localhost", 4532))
        s.sendall(b"\\dump_caps\n")
        chunks = []
        deadline = time.time() + timeout_total
        while time.time() < deadline:
            try:
                data = s.recv(4096)
            except socket.timeout:
                break
            if not data:
                break
            chunks.append(data)
        return b"".join(chunks).decode(errors="replace")
    except Exception as e:
        print(f"[{_ts()}] [vfo_mode] dump_caps error: {e}", flush=True)
        return ""
    finally:
        if s:
            try:
                s.close()
            except Exception:
                pass


def _detect_vfo_mode():
    """機種選択で接続したrigのHamlibバックエンドが MAIN/SUB(2波同時受信機) か
    VFO A/B(通常機) かを\\dump_capsの"VFO list:"行から判定する。
    あわせて"Mode list:"行から、その機種がHamlib上で実際にサポートしている
    モード一覧(C4FM/DSTAR等、機種固有のデジタルモードを含む)も検出し、
    current_mode_listに保存する。
    /radio/openのたびにバックグラウンドで呼ばれ、rig_vfo_mode / current_mode_list を更新する。"""
    global rig_vfo_mode, current_mode_list
    # rigctld のポートが開くまで待つ(dump_caps はリグ接続不要でHamlibの内部データを返すため
    # ポートが開けば即実行できる)。
    for _ in range(30):
        if rigctl_alive():
            break
        time.sleep(0.5)
    # dump_caps は独立したソケット接続を開くため rig_lock は不要。
    # rig_lock を保持したまま実行すると poll_rig の周波数/モード取得が最大3秒ブロックされる。
    # v5.00: 接続直後は応答が遅れて空や途中までになることがあるので、機種名が読めるまで数回試す
    global _caps_probe_ok, rig_is_ic7110
    text = ""
    for _ in range(5):
        text = _dump_caps_text()
        if re.search(r"^Model name:", text, re.M) and "mode list" in text.lower():
            break
        time.sleep(1.0)
    _caps_probe_ok = bool(re.search(r"^Model name:", text, re.M))
    if not text:
        rig_vfo_mode = "ab"  # 判定不能時は最も一般的なA/B型として扱う
        current_mode_list = None  # 検出失敗時は/radio/modes等が静的リストにフォールバック
        print("[vfo_mode] dump_caps empty, defaulting to 'ab'", flush=True)
        return
    if re.search(r"^Model name:\s*IC-7110\s*$", text, re.M):
        rig_is_ic7110 = True   # Hamlib 本体が対応した後の機種番号でも判定できるように
    vfo_line = ""
    mode_line = ""
    targ_line = ""
    for line in text.splitlines():
        low = line.lower()
        if not vfo_line and "vfo list" in low:
            vfo_line = line
        if not mode_line and "mode list" in low:
            mode_line = line
        if not targ_line and "targetable" in low:
            targ_line = line
    # v4.21: "Targetable features: FREQ MODE ..." に FREQ があれば、非選択側VFOを
    #   VFO切替なしで読める(無い機種で読むとHamlibがVFOを一瞬切り替えるため読まない)。
    global rig_targetable_freq
    rig_targetable_freq = "FREQ" in targ_line.split(":", 1)[-1].upper() if targ_line else False
    print(f"[vfo_mode] targetable_freq={rig_targetable_freq} (line: '{targ_line.strip()}')", flush=True)
    tokens = vfo_line.upper()
    # v5.02: 生CATで扱える Yaesu 機だけにする。アイコム等に Yaesu の命令を送ると、周波数が読めなくなっていた。
    #   IC-7110 / IC-9700 / IC-7610 は CI-V で別に扱う(_ms_civ)
    if "MAIN" in tokens and "SUB" in tokens and _ms_yaesu():
        rig_vfo_mode = "mainsub"
    else:
        rig_vfo_mode = "ab"
    print(f"[vfo_mode] detected: {rig_vfo_mode} (line: '{vfo_line.strip()}')", flush=True)

    if ":" in mode_line:
        raw_modes = [m for m in mode_line.split(":", 1)[1].split() if m]
    else:
        raw_modes = []

    # ノイズモードのフィルタリング
    modes = [m for m in raw_modes if m not in _HAMLIB_NOISE_MODES]

    current_mode_list = modes if modes else None
    print(f"[mode_list] raw={raw_modes}", flush=True)
    print(f"[mode_list] filtered: {current_mode_list}", flush=True)


def poll_rig():
    global poll_enabled, last_user_freq_change, last_user_mode_change, _rig_tx_latch_until, last_rig_ok, _timeout_streak
    print("[poll_rig] waiting for rigctld...")
    for _ in range(30):
        if rigctl_alive():
            break
        time.sleep(0.5)
    last_bkin_rig = 0
    last_tuner_rig = 0
    next_nr_rig = 0.0      # v5.04: 次にリグの NR を読む時刻
    _m_skip_remaining = 0  # C4FM モード検出時、m クエリを数サイクルスキップ
    print("[poll_rig] rigctld ready, starting poll loop")
    while True:
        # ★ CI-Vブリッジ稼働中は rigctld を一切触らない。ブリッジがシリアルを占有しているので、
        #   ここで "t" を投げるとタイムアウト→誤 rigctld 再起動→ブリッジとシリアルを奪い合って
        #   D-STAR制御が壊れる(接続失敗/応答なし)。ブリッジ停止で自動的に再開する。
        if civ_bridge_running:
            time.sleep(0.3)
            continue
        # ★ APRS送信中は "t" 問い合わせ自体を止める。tx_raw の結果で radio_cache["tx"] を
        #   毎回上書きしてしまうため、tx_in_progress 側で立てた値がすぐ書き戻されていた。
        if tx_in_progress:
            time.sleep(0.5)
            continue
        rig_beacon_active = aprs_running and aprs_cfg is not None and aprs_cfg.use_rig_modem
        try:
            tx_raw = rigctl_cmd("t")
            if tx_raw:
                tx = int(tx_raw.split()[0]) if tx_raw.split()[0].isdigit() else 0
                if tx and rig_beacon_active:
                    # AUTO BEACON送信はごく短時間(1秒未満)で終わるため、検知したら
                    # M5側の/radio/statusポーリングが確実に拾えるよう表示を少し保持する
                    _rig_tx_latch_until = time.time() + 1.5
                radio_cache["tx"] = bool(tx) or time.time() < _rig_tx_latch_until
                if tx_raw.split()[0].isdigit():
                    last_rig_ok = time.time()  # RPRT -x 等のエラー応答は正常扱いしない
                _timeout_streak = 0
            else:
                # timeout: keep last TX state so watchdog can fire if needed
                tx = int(radio_cache.get("tx", False))
                # Don't restart rigctld during TX: DTR reset would cut transmission
                # Don't count timeouts while a restart is in progress (_rigctld_restarting=True);
                # start_rigctld resets _timeout_streak when it finishes.
                if not tx and not _rigctld_restarting:
                    _timeout_streak += 1
                    # rigctld プロセスが終了していれば即再起動。
                    # プロセスは生きているが応答しない場合は 4 回連続失敗してから再起動
                    # (FT-991 C4FM モードでは 'm' がタイムアウトしても 't' は正常に応答するため
                    #  閾値を低くすると誤再起動 → T 0 送信 → brief TX が発生する)。
                    _proc_dead = rigctld_process is not None and rigctld_process.poll() is not None
                    # FT-991 は接続直後(~45秒)に CAT が一時的に詰まるが自己復帰する(CATとUSB音声が
                    # 同一USBのための既知のクセ)。その間は rigctld を再起動しない — 再起動はシリアル
                    # 再オープンを伴い、かえって詰まりを長引かせるため。プロセス死亡時は機種に関わらず即再起動。
                    _ft991_settling = _is_ft991() and (time.time() - _rig_open_started) < 45.0
                    if (_proc_dead or (_timeout_streak >= 4 and not _ft991_settling)) and current_model and current_cat:
                        print(f"[{_ts()}] [poll_rig] {_timeout_streak} consecutive timeouts (proc_dead={_proc_dead}) — restarting rigctld", flush=True)
                        _timeout_streak = 0
                        _trigger_rigctld_restart(current_model, current_cat, current_baud,
                                                  current_ptt, current_ptt_type)
        except Exception:
            tx = 0
            radio_cache["tx"] = False
            _timeout_streak = 0

        if tx and last_ptt_state == 1:
            # サーバーがPTTを命令した場合のみポーリングをスキップ。
            # last_ptt_state=0 のとき(Hamlibの誤検知など)はスキップしない。
            time.sleep(1.0)  # TX中はrigctld負荷を軽減
            continue

        if not poll_enabled:
            time.sleep(0.2)
            continue

        try:
            # ★ Main/Sub機種はHamlibの抽象化コマンド"f"がraw VS切替後の実際の動作VFOに
            #   追従せず、常にMain側の周波数を返してしまう(実機で確認: S/M(Sub動作)中でも
            #   "f"はMain周波数のまま)。そのためmainsub機種はrig_cycle_idxから現在の動作
            #   VFOを判定し、FA(Main)/FB(Sub)を素のCATクエリで直接読む。
            if rig_vfo_mode == "mainsub":
                # v4.20: リグ本体でMain/Subを切り替えられても追従するよう、5秒ごとに操作側を読み直す
                global _last_vfo_sync
                if time.time() - _last_vfo_sync > 5.0:
                    _last_vfo_sync = time.time()
                    _sync_cycle_idx_from_rig()
                vfo_cmd = "FB" if rig_cycle_idx == 2 else "FA"
                with rig_lock:
                    freq_val = _rig_get_vfo_freq(vfo_cmd)
                if freq_val is not None and time.time() - last_user_freq_change > 0.5:
                    radio_cache["freq"] = freq_val
            elif _ms_civ() and _ic7110_poll_selected():
                pass                       # v4.50: IC-7110 が SUB を選択中(主表示に SUB を入れた)
            else:
                freq_raw = rigctl_cmd("f")
                val = freq_raw.split()[0] if freq_raw else ""
                if val.lstrip("-").isdigit() and time.time() - last_user_freq_change > 0.5 and not _ic7110_on_sub():
                    radio_cache["freq"] = int(val)
                    _ic7110_sub["main_freq"] = int(val)
        except Exception:
            pass

        try:
            if _m_skip_remaining > 0:
                # C4FM モードでは FT-991 が m クエリに応答しないため 2 秒タイムアウト
                # が発生し、並行する T 1 (PTT) もブロックされてラグが生じる。
                # タイムアウト後は数サイクルスキップして T 1 のブロックを防ぐ。
                _m_skip_remaining -= 1
            elif _ic7110_on_sub():
                pass
            else:
                mode_raw = rigctl_cmd("m")
                parts = mode_raw.split() if mode_raw else []
                # v5.00: 送信直後などのエラー応答("RPRT -5" 等)をモード名として記録しない
                #   (アプリが D-STAR ではないと判断し、受信コールの表示が消えていた)。
                if parts and parts[0].startswith("RPRT"):
                    parts = []
                if parts and time.time() - last_user_mode_change > 0.5 and not _ic7110_on_sub():
                    radio_cache["mode"] = parts[0]
                    _ic7110_sub["main_mode"] = parts[0]
                    if len(parts) >= 2 and parts[1].lstrip("-").isdigit():
                        radio_cache["width"] = int(parts[1])
                if not mode_raw:
                    # タイムアウト: 次の 2 サイクルをスキップして T 1 のブロックを防ぐ
                    _m_skip_remaining = 2
        except Exception:
            pass

        if time.time() - last_bkin_rig > 15:
            try:
                if _is_ft991():
                    # FT-991/FT-991A は生CAT("BK;")で BK 状態を読む
                    v = _ft991_read_bkin()
                    if v is not None:
                        radio_cache["bk_in"] = v
                else:
                    for func in ("SBKIN", "FBKIN"):
                        raw = rigctl_cmd(f"u {func}")
                        v = raw.split()[0] if raw else ""
                        if v.lstrip("-").isdigit():
                            radio_cache["bk_in"] = int(v)
                            break
            except Exception:
                pass
            last_bkin_rig = time.time()

        if time.time() - last_tuner_rig > 15:
            try:
                if _is_ftx1():
                    # FTX-1(Yaesu新CAT)は "AC;" で ATU 状態を読む(AC00n; の n)
                    v = _yaesu_read_tuner()
                    if v is not None:
                        radio_cache["tuner"] = 0 if v == 0 else 1
                else:
                    raw = rigctl_cmd("u TUNER")
                    vv = raw.split()[0] if raw else ""
                    if vv.lstrip("-").isdigit():
                        radio_cache["tuner"] = 1 if int(vv) else 0
            except Exception:
                pass
            last_tuner_rig = time.time()

        if time.time() >= next_nr_rig and not radio_cache.get("tx") and not _scope_active:
            try:
                next_nr_rig = time.time() + _rig_nr_poll()
            except Exception:
                next_nr_rig = time.time() + 30.0

        # v4.21: 非選択側VFOの周波数・モード(表示用)。2秒ごと。スコープ掃引中は読まない。
        global _last_sub_poll
        # ★ FT-991 は接続直後(~45秒)に CAT が詰まりやすいので、その間は読まない(60秒待つ)。
        #   読み取りに3回続けて失敗した機種は、その接続中は読まない(応答しない生CATで rigctld を塞がないため)。
        _sub_wait = _is_ft991() and (time.time() - _rig_open_started) < 60.0
        if (not _scope_active and not _sub_wait and (_sub_poll_fails < 3 or time.time() - _last_sub_poll > 30.0)
                and time.time() - _last_sub_poll > 2.0):
            _last_sub_poll = time.time()
            try:
                _poll_sub_vfo()
            except Exception as e:
                print(f"[{_ts()}] [sub_vfo] error: {e}", flush=True)

        # ★ FTX-1内蔵モデムでビーコン運用中は"t"問い合わせの間隔を縮めて、
        #   短時間で終わるAUTO BEACON送信の取りこぼしを減らす
        time.sleep(0.2 if rig_beacon_active else 1.0)


def _sub_vfo_label() -> str:
    """v4.21: 非選択側VFOの表示名。Main/Sub機は操作していない側、A/B機は反対側。不明なら ""。"""
    if rig_vfo_mode == "mainsub":
        # 2波機で Main 単独表示(シングル表示)の時は、Sub側はリグにも出ていないので表示しない。
        #   デュアル表示(M/S, S/M)の時だけ、操作していない側を出す。
        if rig_cycle_idx == 0 or radio_cache.get("dualwatch") == 0:
            return ""
        return "Main" if rig_cycle_idx == 2 else "Sub"
    if rig_ab_side in ("A", "B"):
        return "B" if rig_ab_side == "A" else "A"
    return ""


def _yaesu_mode_name(code: str) -> str:
    """Yaesu新CATのモードコード1文字 → Hamlib風のモード名(_YAESU_MD_CODES の逆引き)。"""
    code = (code or "").upper()
    if code == "E":
        return "C4FM"
    for name, c in _YAESU_MD_CODES.items():
        if c == code:
            return name
    return ""


def _rig_vfo_info(vfo: str):
    """v4.21: Hamlib "+\\get_vfo_info VFOx"(拡張応答)で指定VFOの周波数・モードを読む。
    Targetable FREQ の機種だけで使う(VFOを切り替えずに読める)。失敗時 (None, "")。"""
    with rig_lock:
        s = None
        try:
            s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
            s.settimeout(1.5)
            s.connect(("localhost", 4532))
            s.sendall(f"+\\get_vfo_info {vfo}\n".encode())
            buf = b""
            deadline = time.time() + 1.5
            while time.time() < deadline and b"RPRT" not in buf:
                try:
                    chunk = s.recv(4096)
                except socket.timeout:
                    break
                if not chunk:
                    break
                buf += chunk
            raw = buf.decode(errors="replace")
        except Exception:
            return None, ""
        finally:
            if s:
                try:
                    s.close()
                except Exception:
                    pass
    if "RPRT 0" not in raw:
        return None, ""
    freq, mode = None, ""
    for line in raw.splitlines():
        k, _, v = line.partition(":")
        k = k.strip().lower()
        v = v.strip()
        if k == "freq" and v.split(".")[0].isdigit():
            freq = int(v.split(".")[0])
        elif k == "mode":
            mode = v
    return freq, mode


_last_vfo_toggle = 0.0  # v4.21: 直近のA/B切替時刻。切替直後は主周波数・モードが古いので非選択側を読まない
_mode_by_side = {}   # v4.21: A/B機で各側("A"/"B")が主周波数だった時の最後のモード
_mode_by_freq = {}   # v4.21: 主周波数として見えた周波数→モード(反対側のモードが読めない時の補い)


def _pick_other_vfo(fa, fb, label):
    """v4.21: VFO-A/Bの周波数から、主周波数(radio_cache["freq"])と違う方を非選択側として返す。
    同じ周波数・片方しか読めない時は、側名(label)どおりの方を返す。"""
    main = radio_cache.get("freq") or 0
    if fa and fb and fa != fb and main:
        if fa == main:
            return fb
        if fb == main:
            return fa
    return (fb or fa) if label == "B" else (fa or fb)


def _derive_ab_label(fa, fb, freq, label):
    """v4.21: A/B機の非選択側の名前。既知(label)ならそのまま、未知なら読んだ周波数から判別。"""
    if label or not freq or not fa or not fb or fa == fb:
        return label
    return "B" if freq == fb else "A"


# ===== v4.50: IC-7110 の SUB バンド表示 =====
#   Hamlib の自作定義は VFO A/B だけを扱う(25/26 は常に MAIN 側)ので、SUB は CI-V を直接送って読む。
#   ・リグが SUB を選んでいる間: 切り替えずに読める(03/04)
#   ・リグが MAIN を選んでいる間: 一瞬だけ SUB を選んで読み、すぐ MAIN に戻す(07 D1 → 03/04 → 07 D0)。
#     受信の邪魔にならないよう、接続直後・SUB操作から戻った時・A/Bボタンを押した時だけ行う。
#   ・デュアルワッチ OFF の時と送信中は切り替えない。
#   ・v5.02: アプリの DW ボタンでデュアルワッチを ON/OFF できる(16 59。/radio/dualwatch)
#   ・v5.02: IC-9700 / IC-7610 も同じ手順で扱う(07 D0/D1/D2/B0 と 03〜06 は共通。デュアルワッチの命令だけ違う)
rig_is_ic7110 = False
#   Hamlib 機種番号: (CI-Vアドレス, デュアルワッチの読み出し, ON, OFF)
_MS_CIV_RIGS = {
    3081: (0xA2, "1659", "165901", "165900"),     # IC-9700
    3078: (0x98, "07C2", "07C1", "07C0"),         # IC-7610
}


def _ms_civ():
    """v5.02: CI-V で MAIN/SUB を扱う機種なら (アドレス, DW読み出し, ON, OFF)。それ以外は None"""
    if rig_is_ic7110:
        return (0xBA, "1659", "165901", "165900")
    try:
        return _MS_CIV_RIGS.get(int(current_model or 0))
    except (TypeError, ValueError):
        return None


def _ms_yaesu() -> bool:
    """v5.02: 生CAT(FA/FB・VS・FR)で MAIN/SUB を扱う Yaesu 機(FTX-1 等)か。FT-847・FT-980 は命令の形が違うので除く"""
    try:
        m = int(current_model or 0)
    except (TypeError, ValueError):
        return False
    return 1000 <= m < 2000 and m not in (1001, 1031, 1038)


_caps_probe_ok = True        # 直近の \dump_caps で機種名まで読めたか
_ic7110_sub = {}


def _ic7110_reset():
    _ic7110_sub.clear()
    _ic7110_sub.update(need=True, echo=False, freq=0, mode="", toggle=0.0, retry_at=0.0, fails=0,
                       side="Main", main_freq=0, main_mode="")
    radio_cache["sub_note"] = ""
    radio_cache["vfo_side"] = ""
    radio_cache["dualwatch"] = -1


_ic7110_reset()


def _ic7110_note(text: str):
    """アプリのログで原因を追えるよう、直近の状態を /radio/status の sub_note に入れる。"""
    if radio_cache.get("sub_note") != text:
        radio_cache["sub_note"] = text
        print(f"[{_ts()}] [ic7110_sub] {text}", flush=True)


def _ic7110_civ(payload: str, nrep: int, tries: int = 2):
    """rig_lock を持った状態で呼ぶ。CI-V を1つ送り、返事の中身(FB/FA を含む)を返す。読めなければ None。
    nrep = 正常時の返事フレームの長さ。エコーバックONのリグではエコーごと読む。"""
    adr = bytes(((_ms_civ() or (0xBA,))[0],))
    body = bytes.fromhex(payload)
    frame = b"\xfe\xfe" + adr + b"\xe0" + body + b"\xfd"
    tx = ";".join(f"0x{b:02X}" for b in frame)
    for _ in range(tries):
        term = str(len(frame) + nrep) if _ic7110_sub.get("echo") else "icom"
        raw = ""
        try:
            with socket.create_connection(("localhost", 4532), timeout=1.0) as s:
                s.settimeout(2.5)
                s.sendall(f"+\\send_raw {term} {tx}\n".encode())
                buf = b""
                while b"RPRT" not in buf:
                    chunk = s.recv(4096)
                    if not chunk:
                        break
                    buf += chunk
                raw = buf.decode(errors="replace")
        except Exception:
            return None
        got = bytes(int(x, 16) for x in re.findall(r"0x([0-9a-f]{2})\b", raw.split("answer:", 1)[-1])) if "answer:" in raw else b""
        for f in got.split(b"\xfd")[:-1]:
            i = f.rfind(b"\xfe\xfe")
            f = f[i + 2:] if i >= 0 else b""
            if f[:2] == adr + b"\xe0":
                _ic7110_sub["echo"] = True      # 自分の送信が返ってきた → 次からエコー込みで読む
            elif f[:2] == b"\xe0" + adr:
                p = f[2:]
                if p in (b"\xfb", b"\xfa") or (p.startswith(body) and len(p) > len(body)):
                    return p
        time.sleep(0.05)
    return None


# ===== v5.01: 変調入力(MOD Input)の自動切替 =====
#   アイコム機の CI-V 1A 05 <項目2バイト> <値> で変調入力を切り替える。
#   ・active  : クライアントの通信がある間。音声(DATA OFF MOD)=MIC+USB、データ(DATA MOD)=USB
#   ・released: 全クライアントの通信が30秒途絶えた時。active にする前の値に戻す(v5.02。分からない時は 音声=MIC、データ=USB)
#   項目番号も値も機種ごとに違うため、表にある機種(Hamlib機種番号)だけを対象にする。
#   状態はファイル(/dev/shm)に置く。api.py は :8000 と :50000 の2プロセスで動くため。
#   Hamlib機種番号: (CI-Vアドレス, 音声側の項目, データ側の項目, MIC, USB, MIC+USB, 値の最大)
_MOD_RIGS = {
    3085: (0xA4, "0118", ("0119",), 0, 1, 2, 3),                    # IC-705
    3090: (0xAC, "0126", ("0127",), 0, 1, 2, 3),                    # IC-905
    3081: (0xA2, "0115", ("0116",), 0, 3, 4, 5),                    # IC-9700
    3078: (0x98, "0091", ("0092", "0093", "0094"), 0, 3, 4, 5),     # IC-7610 (DATA1-3)
    3094: (0xB6, "0084", ("0085",), 0, 1, 3, 5),                    # IC-7300MK2
    3073: (0x94, "0066", ("0067",), 0, 3, 4, 4),                    # IC-7300
    _IC7110_LOCAL_MODEL: (0xBA, "0127", ("0128",), 0, 1, 3, 5),     # IC-7110
}
_MOD_IDLE_SEC = 30.0
_MOD_TOUCH_FILE = "/dev/shm/wifirig_mod_touch"
_MOD_STATE_FILE = "/dev/shm/wifirig_mod_state"
_mod_lock = threading.Lock()
_mod_last_touch = 0.0      # 最後に touch ファイルを更新した時刻(書き込みは1秒に1回まで)
_mod_echo = {}             # CI-Vアドレス -> エコーバックONか
# v5.02: active にする前の値 {"機種番号": [音声側, データ側1, …]}。戻し終えたら消す。
#   Pi を再起動しても残るよう、/dev/shm ではなくディスクに置く
_MOD_ORIG_FILE = _FASTAPI_DIR / "mod_orig.json"


def _mod_orig_all() -> dict:
    try:
        d = _json.loads(_MOD_ORIG_FILE.read_text())
        return d if isinstance(d, dict) else {}
    except Exception:
        return {}


def _mod_orig(model: int):
    """保存した元の値。無い・壊れている時は None"""
    rig, v = _MOD_RIGS.get(model), _mod_orig_all().get(str(model))
    if rig and isinstance(v, list) and len(v) == 1 + len(rig[2]) and all(type(x) is int and 0 <= x <= rig[6] for x in v):
        return v
    return None


def _mod_set_orig(model: int, v) -> bool:
    """v=None で消す。途中で電源が切れても壊れないよう、別名で書いてから置き換える"""
    d = _mod_orig_all()
    if v is None:
        if str(model) not in d:
            return True
        d.pop(str(model))
    else:
        d[str(model)] = v
    tmp = _MOD_ORIG_FILE.with_suffix(".tmp")
    try:
        with open(tmp, "w") as f:
            f.write(_json.dumps(d))
            f.flush()
            os.fsync(f.fileno())
        os.replace(tmp, _MOD_ORIG_FILE)
        return True
    except OSError as e:
        print(f"[{_ts()}] [mod_input] save orig failed: {e}", flush=True)
        return False


def _mod_touch():
    global _mod_last_touch
    now = time.time()
    if now - _mod_last_touch < 1.0:
        return
    _mod_last_touch = now
    try:
        with open(_MOD_TOUCH_FILE, "w") as f:
            f.write("1")
    except OSError:
        pass


def _mod_idle_sec() -> float:
    try:
        return max(0.0, time.time() - os.path.getmtime(_MOD_TOUCH_FILE))
    except OSError:
        return 1e9


def _mod_is_owner() -> bool:
    """監視は :8000 のプロセスだけで行う(:50000 は音声用)。"""
    import sys
    return "50000" not in sys.argv


def _mod_model() -> int:
    """対象の Hamlib 機種番号。自動切替が OFF の時は 0(対象外)。"""
    m = _IC7110_LOCAL_MODEL if rig_is_ic7110 else current_model   # 本家Hamlibの機種番号でも 7110 と判る
    auto = current_mod_auto
    if not _mod_is_owner():
        # 音声用プロセスは /radio/open を受けていないので、保存された選択内容を読む
        try:
            d = _json.loads(_RIG_STATE_FILE.read_text())
            m, auto = d.get("model"), d.get("mod_auto", False)
        except Exception:
            pass
    if not auto:
        return 0
    try:
        return int(m or 0)
    except (TypeError, ValueError):
        return 0


def _mod_state() -> str:
    try:
        with open(_MOD_STATE_FILE) as f:
            return f.read().strip()
    except OSError:
        return ""


def _mod_set_state(v: str):
    try:
        with open(_MOD_STATE_FILE, "w") as f:
            f.write(v)
    except OSError:
        pass


def _mod_forget():
    _mod_set_state("")


def _mod_civ(addr: int, payload: str, nrep: int, tries: int = 5):
    """rig_lock を持った状態で呼ぶ。CI-V を1つ送り、返事の中身を返す(作りは _ic7110_civ と同じ)。
    ダイヤル操作の通知(トランシーブ)が先に読めてしまうことがあるので、違う返事なら送り直す。"""
    body = bytes.fromhex(payload)
    frame = bytes((0xFE, 0xFE, addr, 0xE0)) + body + b"\xfd"
    tx = ";".join(f"0x{b:02X}" for b in frame)
    for _ in range(tries):
        term = str(len(frame) + nrep) if _mod_echo.get(addr) else "icom"
        try:
            with socket.create_connection(("localhost", 4532), timeout=1.0) as s:
                s.settimeout(2.5)
                s.sendall(f"+\\send_raw {term} {tx}\n".encode())
                buf = b""
                while b"RPRT" not in buf:
                    chunk = s.recv(4096)
                    if not chunk:
                        break
                    buf += chunk
        except OSError:
            return None
        raw = buf.decode(errors="replace")
        got = bytes(int(x, 16) for x in re.findall(r"0x([0-9a-fA-F]{2})\b", raw.split("answer:", 1)[-1])) if "answer:" in raw else b""
        for f in got.split(b"\xfd")[:-1]:
            i = f.rfind(b"\xfe\xfe")
            f = f[i + 2:] if i >= 0 else b""
            if f[:2] == bytes((addr, 0xE0)):
                _mod_echo[addr] = True
            elif f[:2] == bytes((0xE0, addr)):
                p = f[2:]
                if p in (b"\xfb", b"\xfa") or (p.startswith(body) and len(p) > len(body)):
                    return p
        time.sleep(0.05)
    return None


def _mod_get(rig, item: str):
    """rig_lock を持った状態で呼ぶ。今の値。読めない・想定外の値の時は None"""
    r = _mod_civ(rig[0], "1A05" + item, 10)
    return r[4] if r and len(r) == 5 and r[4] <= rig[6] else None


def _mod_put(rig, item: str, value: int) -> bool:
    """rig_lock を持った状態で呼ぶ。今の値を読み、違う時だけ書いて読み返す。
    読めない・想定外の値の時は書かない(別の機種・別の設定を壊さないため)。"""
    addr = rig[0]
    q = "1A05" + item

    def _read():
        return _mod_get(rig, item)

    cur = _read()
    if cur is None:
        return False
    if cur == value:
        return True
    if _mod_civ(addr, f"{q}{value:02X}", 6) == b"\xfa":
        return False
    return _read() == value     # OK応答は取りこぼすことがあるので、読み返した値で判断する


def _mod_apply(state: str, lock_timeout: float = 3.0, model: int = 0) -> bool:
    """変調入力を active / released にする。対象外の機種・ブリッジ中・rigctld再起動中は何もしない。"""
    model = model or _mod_model()
    rig = _MOD_RIGS.get(model)
    if not rig or civ_bridge_running or _rigctld_restarting:
        return False
    addr, voice, data, mic, usb, mic_usb, _ = rig
    with _mod_lock:
        if _mod_state() == f"{model}:{state}":
            return True
        if not rig_lock.acquire(timeout=lock_timeout):
            return False
        try:
            orig = _mod_orig(model)
            if state == "active":
                if orig is None:
                    # v5.02: 変える前の値を保存する。前回戻せなかった値が残っていれば、それを使い続ける。
                    #   読めない・保存できない時は、元に戻せなくなるので変えない
                    orig = [_mod_get(rig, i) for i in (voice, *data)]
                    late = _mod_orig(model)      # 読んでいる間に、もう一方のプロセスが先に保存していた
                    if late is not None:
                        orig = late
                    elif None in orig or not _mod_set_orig(model, orig):
                        print(f"[{_ts()}] [mod_input] active -> NG (orig={orig})", flush=True)
                        return False
                want = [mic_usb] + [usb] * len(data)
            else:
                want = orig or [mic] + [usb] * len(data)
            # 音声側を先に書く(送信直前に呼ばれた時、少しでも早く使えるように)
            ok = _mod_put(rig, voice, want[0])
            for d, v in zip(data, want[1:]):
                ok = _mod_put(rig, d, v) and ok
        finally:
            rig_lock.release()
        if ok:
            _mod_set_state(f"{model}:{state}")
            if state == "released":
                _mod_set_orig(model, None)
        print(f"[{_ts()}] [mod_input] {state} {want} -> {'OK' if ok else 'NG'}", flush=True)
        return ok


def _mod_before_ptt():
    """T 1 の直前に呼ぶ。released のままなら MIC+USB に戻してから送信する。
    書き込みに失敗しても送信は止めない(手動で設定している利用者の送信を妨げないため)。"""
    try:
        model = _mod_model()
        if model not in _MOD_RIGS:
            return
        _mod_touch()
        if _mod_state() != f"{model}:active":
            _mod_apply("active")
    except Exception as e:
        print(f"[{_ts()}] [mod_input] before_ptt: {e}", flush=True)


def _mod_pi_busy() -> bool:
    """アプリがいなくても Pi だけで送信しうる状態。この間は released にしない。"""
    return bool(aprs_running or tx_in_progress or _ft8_tx_active or _morse_sending
                or _auto_tx.get("active") or _cq_auto.get("active"))


def _mod_step() -> bool:
    """1回分の監視。書き込みに失敗した時だけ False。"""
    model = _mod_model()
    want = "active" if (_mod_idle_sec() < _MOD_IDLE_SEC or _mod_pi_busy()) else "released"
    if not model:
        # v5.02: 使用中に OFF にされた。元の値が残っていれば一度だけ戻し、以後は触らない
        model = _IC7110_LOCAL_MODEL if rig_is_ic7110 else int(current_model or 0)
        if _mod_orig(model) is None:
            return True
        want = "released"
    if model not in _MOD_RIGS or civ_bridge_running or _rigctld_restarting:
        return True
    if _mod_state() == f"{model}:{want}":
        return True
    if want == "released" and last_ptt_state == 1:
        # 通常は watchdog_heartbeat が5秒で切っている。残っていればここで切ってから戻す
        ptt(0)
    if radio_cache.get("tx"):
        return True      # 送信中は書き換えない。次の回でやり直す
    if not rigctl_alive():
        return True      # まだリグに接続していない
    return _mod_apply(want, model=model)


def _mod_loop():
    if not _mod_is_owner():
        return
    # v5.02: 元の値を保存しない版(5.02 の試験版まで)が active にしたまま更新された時。元が分からないので MIC / USB とする
    m, _, st = _mod_state().partition(":")
    if st == "active" and m.isdigit() and int(m) in _MOD_RIGS and _mod_orig(int(m)) is None:
        r = _MOD_RIGS[int(m)]
        _mod_set_orig(int(m), [r[3]] + [r[4]] * len(r[2]))
    _mod_forget()
    time.sleep(10)       # API再起動の直後は、使用中のアプリの通信が届くのを待ってから判断する
    fails = 0
    while True:
        try:
            fails = 0 if _mod_step() else fails + 1
        except Exception as e:
            fails += 1
            print(f"[{_ts()}] [mod_input] {e}", flush=True)
        # 応答しないリグに送り続けない(5回失敗したら60秒おき)
        time.sleep(1.0 if fails == 0 else 5.0 if fails < 5 else 60.0)


_IC7110_MODES = {0x00: "LSB", 0x01: "USB", 0x02: "AM", 0x03: "CW", 0x04: "RTTY", 0x05: "FM",
                 0x06: "WFM", 0x07: "CWR", 0x08: "RTTYR", 0x17: "D-STAR"}
_IC7110_CODES = {**{v: (k, 0) for k, v in _IC7110_MODES.items()}, "DSTAR": (0x17, 0), "DV": (0x17, 0),
                 "PKTLSB": (0x00, 1), "PKTUSB": (0x01, 1), "PKTFM": (0x05, 1), "FM-D": (0x05, 1), "AM-D": (0x02, 1)}


def _ic7110_read_selected():
    """rig_lock を持った状態で呼ぶ。今リグが選んでいるバンドの (周波数, モード名)。"""
    f = _ic7110_civ("03", 11)
    freq = None
    if f and len(f) == 6 and all((b >> 4) < 10 and (b & 15) < 10 for b in f[1:]):
        freq = int("".join(f"{b:02x}" for b in reversed(f[1:])))
    m = _ic7110_civ("04", 8)
    return freq, (_IC7110_MODES.get(m[1], "") if m and len(m) >= 2 else "")


def _ic7110_back_to_main() -> bool:
    """rig_lock を持った状態で呼ぶ。MAIN 選択に戻ったことを確かめるまで繰り返す。"""
    for _ in range(5):
        _ic7110_civ("07D0", 6)
        if _ic7110_civ("07D2", 8) == b"\x07\xd2\x00":
            return True
        time.sleep(0.1)
    return False


def _ic7110_set_side(side: str):
    if _ic7110_sub.get("side") != side:
        _ic7110_sub["side"] = side
        if side == "Main":
            _ic7110_sub["need"] = True     # リグ側の操作で SUB から戻った時は、最後の値をもう一度読む
    radio_cache["vfo_side"] = side


def _ic7110_on_sub() -> bool:
    return _ms_civ() is not None and _ic7110_sub.get("side") == "Sub"


def _ic7110_read_dw() -> int:
    """v5.02: rig_lock を持った状態で呼ぶ。デュアルワッチ(1=ON 0=OFF -1=読めない)。表示用の値も更新する"""
    q = _ms_civ()[1]
    r = _ic7110_civ(q, 8)
    dw = r[2] if r in (bytes.fromhex(q) + b"\x00", bytes.fromhex(q) + b"\x01") else -1
    if dw >= 0:
        radio_cache["dualwatch"] = dw
    return dw


def _ic7110_show_other():
    """選んでいない側の周波数・モードを sub_* に入れる(SUB 操作中は MAIN 側)。"""
    st = _ic7110_sub
    f, m, l = ((st["main_freq"], st["main_mode"], "Main") if st["side"] == "Sub" else (st["freq"], st["mode"], "Sub"))
    radio_cache.update(sub_freq=f, sub_mode=m if f else "", sub_label=l if f else "")


def _ic7110_poll_selected() -> bool:
    """poll_rig から毎回呼ぶ。リグが SUB を選んでいれば、その周波数・モードを主表示に入れて True。
    MAIN なら False(従来どおり Hamlib の f / m で読む。25/26 は常に MAIN 側)。"""
    st = _ic7110_sub
    with rig_lock:
        sel = _ic7110_civ("07D2", 8)
        if sel == b"\x07\xd2\x01":
            _ic7110_set_side("Sub")
            freq, mode = _ic7110_read_selected()
        elif sel == b"\x07\xd2\x00":
            _ic7110_set_side("Main")
            return False
        else:
            return st["side"] == "Sub"
    if freq:
        st.update(freq=freq, mode=mode)
        if time.time() - last_user_freq_change > 0.5:
            radio_cache["freq"] = freq
        if mode and time.time() - last_user_mode_change > 0.5:
            radio_cache["mode"] = mode
    _ic7110_show_other()
    return True


def _ic7110_toggle(swap: bool = False) -> str:
    """アプリのボタン。swap=False: MAIN/SUB の選択を切り替える。swap=True: MAIN と SUB の中身を入れ替える(07 B0)。
    送信中は何もしない。操作後の側("Main"/"Sub")を返す。"""
    global last_user_freq_change, last_user_mode_change
    st = _ic7110_sub
    if tx_in_progress or last_ptt_state == 1 or radio_cache.get("tx"):
        return st["side"]
    with rig_lock:
        if _ic7110_civ("1C00", 8) != b"\x1c\x00\x00":
            return st["side"]
        sel = _ic7110_civ("07D2", 8)
        if sel not in (b"\x07\xd2\x00", b"\x07\xd2\x01"):
            return st["side"]
        if sel[2] == 1:
            f, m = _ic7110_read_selected()
            if f:
                st.update(freq=f, mode=m)
        if swap:
            r = _ic7110_civ("07B0", 6, tries=1)      # 再送すると元に戻ってしまうので1回だけ
            if r == b"\xfb" and st["freq"] and st["main_freq"]:
                st.update(freq=st["main_freq"], mode=st["main_mode"], main_freq=st["freq"], main_mode=st["mode"])
        else:
            r = _ic7110_civ("07D0" if sel[2] == 1 else "07D1", 6)
        now = _ic7110_civ("07D2", 8)
        dw = _ic7110_read_dw()
        side = "Sub" if now == b"\x07\xd2\x01" else "Main" if now == b"\x07\xd2\x00" else st["side"]
        _ic7110_set_side(side)
        if side == "Sub":
            f, m = _ic7110_read_selected()
            if f:
                st.update(freq=f, mode=m)
        # 今読んだばかりなので、確認のための一瞬の切替はしない(入れ替え後は読み直す)
        if dw == 0 and side == "Main":
            st.update(freq=0, mode="")               # SUBなし: 小さい表示を消す
        st.update(need=swap or not st["freq"], retry_at=0.0, toggle=_last_vfo_toggle)
    _ic7110_note(f"{'swap' if swap else 'select'}: {r.hex() if r else 'no reply'} -> {side}")
    f, m = (st["freq"], st["mode"]) if side == "Sub" else (st["main_freq"], st["main_mode"])
    if f:
        radio_cache["freq"] = f
        last_user_freq_change = time.time()
    if m:
        radio_cache["mode"] = m
        last_user_mode_change = time.time()
    _ic7110_show_other()
    return side


def _ic7110_set_dw(on: bool) -> bool:
    """v5.02: デュアルワッチを ON/OFF する。OFF にする時は先に MAIN を選ぶ。送信中は何もしない。望みの状態になったら True"""
    global last_user_freq_change, last_user_mode_change
    st = _ic7110_sub
    if tx_in_progress or last_ptt_state == 1 or radio_cache.get("tx"):
        return False
    with rig_lock:
        if _ic7110_civ("1C00", 8) != b"\x1c\x00\x00":
            return False
        was_sub = _ic7110_civ("07D2", 8) == b"\x07\xd2\x01"
        if not on and was_sub and not _ic7110_back_to_main():
            return False
        r = _ic7110_civ(_ms_civ()[2 if on else 3], 6)
        ok = _ic7110_read_dw() == int(on)
        if not on and was_sub:
            _ic7110_set_side("Main")
            if st["main_freq"]:
                radio_cache["freq"] = st["main_freq"]
                last_user_freq_change = time.time()
            if st["main_mode"]:
                radio_cache["mode"] = st["main_mode"]
                last_user_mode_change = time.time()
        if ok:
            st.update(freq=0 if not on or not was_sub else st["freq"], need=True, retry_at=0.0)    # SUB は読み直す
    _ic7110_note(f"dualwatch {'on' if on else 'off'}: {r.hex() if r else 'no reply'} -> {'ok' if ok else 'NG'}")
    _ic7110_show_other()
    return ok


def _yaesu_set_dw(on: bool) -> bool:
    """v5.02: vfo_toggle_lock を持った状態で呼ぶ。FTX-1 等の2波受信を ON(FR00)/OFF(FR01) にする。
    OFF にする時は MAIN 操作にしてから単独にする。望みの状態になったら True"""
    if tx_in_progress or last_ptt_state == 1 or radio_cache.get("tx"):
        return False
    if on:
        if _yaesu_dw_read() != 1:
            _rig_apply_cycle_idx_locked(1)
    else:
        _rig_apply_cycle_idx_locked(0)
    time.sleep(0.3)
    dw = _yaesu_dw_read()
    if dw < 0:
        time.sleep(0.3)
        dw = _yaesu_dw_read()
    _yaesu_show_side(dw)
    if not on:
        radio_cache.update(sub_freq=0, sub_mode="", sub_label="")
    return dw == int(on)


def _yaesu_dw_read() -> int:
    """FR の返事から 1=2波 0=単独 -1=読めない(この機種では DW ボタンを出さない)"""
    with rig_lock:
        m = re.match(r"FR0([01]);", _rig_query_raw("FR") or "")
    return -1 if not m else 1 if m.group(1) == "0" else 0


def _yaesu_show_side(dw: int):
    """アプリに知らせる状態を更新する"""
    radio_cache["vfo_side"] = _VFO_CYCLE_LABELS[rig_cycle_idx]
    radio_cache["dualwatch"] = dw


def _ic7110_sub_set_freq(f: int) -> str:
    d = f"{int(f):010d}"
    with rig_lock:
        r = _ic7110_civ("05" + "".join(d[i:i + 2] for i in (8, 6, 4, 2, 0)), 6)
    return "RPRT 0" if r == b"\xfb" else "RPRT -9" if r else "RPRT -5"


def _ic7110_sub_set_mode(mode: str) -> str:
    code = _IC7110_CODES.get(mode.upper())
    if not code:
        return "RPRT -1"
    with rig_lock:
        r = _ic7110_civ(f"06{code[0]:02X}", 6)
        if r == b"\xfb" and code[0] in (0, 1, 2, 5):
            _ic7110_civ("1A060101" if code[1] else "1A060000", 6)
    return "RPRT 0" if r == b"\xfb" else "RPRT -9" if r else "RPRT -5"


def _poll_sub_ic7110():
    global _sub_poll_fails
    st = _ic7110_sub
    if tx_in_progress or last_ptt_state == 1 or radio_cache.get("tx"):
        return
    if _last_vfo_toggle != st["toggle"]:
        st.update(toggle=_last_vfo_toggle, need=True, retry_at=0.0)
    with rig_lock:
        sel = _ic7110_civ("07D2", 8)
        if sel in (b"\x07\xd2\x00", b"\x07\xd2\x01"):
            st["fails"] = _sub_poll_fails = 0
        else:
            st["fails"] += 1
            _sub_poll_fails = st["fails"]   # 3回続いたら poll_rig 側で30秒おきにする(rig_lock を塞がない)
            _ic7110_note(f"band select unreadable: {sel.hex() if sel else 'no reply'}")
            if st["fails"] >= 3:
                radio_cache.update(sub_freq=0, sub_mode="", sub_label="")
            return
        dw = _ic7110_read_dw()
        _ic7110_set_side("Sub" if sel[2] == 1 else "Main")
        if sel[2] == 1:
            _ic7110_note("ok: sub selected")      # 周波数・モードは _ic7110_poll_selected が毎秒読む
        elif dw == 0:
            st.update(need=True, freq=0, mode="", retry_at=0.0)
            _ic7110_note("dualwatch off")
            radio_cache.update(sub_freq=0, sub_mode="", sub_label="")
            return
        elif st["need"] and time.time() >= st["retry_at"]:
            if _ic7110_civ("1C00", 8) != b"\x1c\x00\x00":
                return                 # 送信中(または確認できない)なら切り替えない
            why = ""
            freq, mode = None, ""
            try:
                r = _ic7110_civ("07D1", 6)
                now = _ic7110_civ("07D2", 8)
                if now == b"\x07\xd2\x01":
                    freq, mode = _ic7110_read_selected()
                    why = "" if freq else "sub freq unreadable"
                else:
                    why = f"sub select refused: {r.hex() if r else 'no reply'} / {now.hex() if now else 'no reply'}"
            finally:
                back = _ic7110_back_to_main()
            if not back:
                why = (why + " / " if why else "") + "could not confirm return to MAIN"
            if freq:
                st.update(freq=freq, mode=mode, need=False)
            else:
                st["retry_at"] = time.time() + 30.0
            _ic7110_note(why or f"ok: read by switching (dw={dw})")
    _ic7110_show_other()


def _poll_sub_vfo():
    """v4.21: 非選択側VFOの周波数・モードを読んで radio_cache の sub_* に入れる。
      ・Main/Sub機(FTX-1等): 生CAT FA/FB と MD0/MD1(操作していない側)
      ・FT-991: 生CAT "OI;"(反対側VFOの情報。IFと同じ書式)
      ・その他A/B機: Hamlib が Targetable FREQ の機種だけ get_vfo_info
    どれにも当てはまらない機種(読むとVFOが切り替わってしまう機種)は表示しない。"""
    # v4.21: A/B切替直後は radio_cache の主周波数・モードがまだ切替前の値なので、
    #   この間に読むと主/非選択側を取り違え、モードの記録も誤る。3秒待ってから読む。
    if time.time() - _last_vfo_toggle < 3.0:
        return
    if _ms_civ():
        _poll_sub_ic7110()
        return
    label = _sub_vfo_label()
    freq, mode = None, ""
    try:
        mf = int(radio_cache.get("freq") or 0)
        if mf and radio_cache.get("mode"):
            _mode_by_freq[mf] = radio_cache["mode"]
            if len(_mode_by_freq) > 50:
                _mode_by_freq.pop(next(iter(_mode_by_freq)))
    except Exception:
        pass
    # v4.21: A/B機で現在の側が未取得("")でも、FA/FB(またはVFOA/B)を読めば主周波数と
    #   一致する方から側を判別できるので読みに行く(アプリが vfo_current を呼ばない場合の対策)。
    if label or rig_vfo_mode != "mainsub":
        if rig_vfo_mode == "mainsub":
            with rig_lock:
                freq = _rig_get_vfo_freq("FA" if label == "Main" else "FB")
                raw = _rig_query_raw("MD0" if label == "Main" else "MD1")
            m = re.search(r"MD[01]([0-9A-F])", raw or "")
            if m:
                mode = _yaesu_mode_name(m.group(1))
        elif _is_ft991():
            # FA(VFO-A)とFB(VFO-B)を両方読み、主周波数と違う方を非選択側とする。
            # ★ v4.21: "OI;" は FT-991 で応答が無いことがあり、rigctld が応答待ちで塞がって
            #   接続できなくなる原因になったため使わない。モードは主周波数として見えた時の記録から補う。
            with rig_lock:
                fa = _rig_get_vfo_freq("FA")
                fb = _rig_get_vfo_freq("FB") if fa else None
            freq = _pick_other_vfo(fa, fb, label) if (fa and fb) else None
            if freq:
                label = _derive_ab_label(fa, fb, freq, label)
            if freq:
                # 周波数で覚えたモードが無ければ、その側が主だった時の最後のモードで補う
                mode = _mode_by_freq.get(freq, "") or _mode_by_side.get(label, "")
                # 今の主側(非選択側の反対)のモードを覚えておく → A/B切替後に反対側のモードとして使える
                _cur_side = {"A": "B", "B": "A"}.get(label, "")
                if _cur_side and radio_cache.get("mode"):
                    _mode_by_side[_cur_side] = radio_cache["mode"]
        elif rig_targetable_freq:
            fa, ma = _rig_vfo_info("VFOA")
            fb, mb = _rig_vfo_info("VFOB")
            freq = _pick_other_vfo(fa, fb, label)
            mode = ma if (freq and freq == fa and freq != fb) else mb if freq == fb else (mb if label == "B" else ma)
            label = _derive_ab_label(fa, fb, freq, label)
    global _sub_poll_fails
    if freq and not label:
        # A/Bが同じ周波数などで側が判別できない時は失敗扱いにせず、前回の表示をそのまま残す
        #   (毎回消すとアプリ側で表示が出たり消えたりする)
        return
    if freq:
        _sub_poll_fails = 0
        if not mode and radio_cache.get("sub_freq") == freq:
            mode = radio_cache.get("sub_mode", "")   # モードが補えなかった回は前回のモードを残す
        radio_cache.update(sub_freq=freq, sub_mode=mode, sub_label=label)
    else:
        if label or rig_vfo_mode != "mainsub":
            _sub_poll_fails += 1
            if _sub_poll_fails == 3:
                print(f"[{_ts()}] [sub_vfo] 3 consecutive failures — retry every 30s", flush=True)
        # v4.21: FT-991 はCATが時々1回だけ応答しないことがある。1〜2回の失敗では表示を消さず
        #   前回の値を残し(ちらつき防止)、3回続いた時だけ消す。側が無い(シングル表示等)時はすぐ消す。
        if not label and rig_vfo_mode == "mainsub":
            radio_cache.update(sub_freq=0, sub_mode="", sub_label="")
        elif _sub_poll_fails >= 3:
            radio_cache.update(sub_freq=0, sub_mode="", sub_label="")


def poll_signal():
    global poll_enabled
    for _ in range(30):
        if rigctl_alive():
            break
        time.sleep(0.5)
    last_power = 0
    last_sql = 0
    while True:
        is_tx = tx_in_progress or radio_cache.get("tx", False)
        if is_tx:
            # TX中はRFOUTPUTとALCをポーリング
            try:
                raw = rigctl_cmd("l RFPOWER_METER")
                val = raw.split()[0] if raw else ""
                if val:
                    radio_cache["rf_out"] = float(val)
            except Exception:
                pass
            try:
                raw = rigctl_cmd("l ALC")
                val = raw.split()[0] if raw else ""
                if val:
                    radio_cache["alc"] = float(val)
            except Exception:
                pass
            time.sleep(0.3)
            continue

        # TX終了時にメーターをクリア
        if radio_cache.get("rf_out", 0.0) != 0.0 or radio_cache.get("alc", 0.0) != 0.0:
            radio_cache["rf_out"] = 0.0
            radio_cache["alc"]    = 0.0

        # バンドスコープ掃引中はVFOを高速に動かしているため、通常のSTRENGTH
        # ポーリングは行わない(rig_lock競合でスイープが遅くなるのを防ぐ)。
        if _scope_active:
            time.sleep(0.2)
            continue

        try:
            raw = rigctl_cmd("l STRENGTH")
            val = raw.split()[0] if raw else ""
            if val:
                sig = float(val)
                radio_cache["signal"] = sig
        except Exception:
            pass

        if time.time() - last_power > 5:
            try:
                raw = rigctl_cmd("l RFPOWER")
                val = raw.split()[0] if raw else ""
                if val:
                    radio_cache["power"] = float(val)
            except Exception:
                pass
            last_power = time.time()

        if time.time() - last_sql > 5:
            try:
                raw = rigctl_cmd("l SQL")
                val = raw.split()[0] if raw else ""
                if val:
                    radio_cache["sql"] = float(val)
            except Exception:
                pass
            last_sql = time.time()

        time.sleep(1.0)


def watchdog_heartbeat():
    global last_heartbeat, last_ptt_state
    while True:
        # last_ptt_state=1 のときのみ watchdog を発動する。
        # last_ptt_state=0 のとき(Hamlibの誤検知・外部PTT等)は T 0 を送らない。
        # FT-991 の C4FM モードで rigctl t が誤って 1 を返す場合、
        # watchdog が T 0 を送り続けて断続送信を引き起こすのを防ぐ。
        if radio_cache.get("tx", False) and last_ptt_state == 1:
            # APRS TX 中は direwolf が PTT を管理するので watchdog を抑制
            if not tx_in_progress and time.time() - last_heartbeat > 5.0:
                print(f"[{_ts()}] *** [PTT OFF] watchdog: heartbeat lost -> TX OFF", flush=True)
                try:
                    rigctl_cmd_priority("T 0")
                except Exception:
                    pass
                radio_cache["tx"] = False
                last_ptt_state = 0  # 次のハートビートでTXを再開できるようリセット
        time.sleep(0.1)


def _ensure_venv_numpy():
    """numpy が venv にない場合に自動インストールする。起動時・UpdatePi 後に呼ばれる。"""
    try:
        import numpy  # noqa: F401
        return  # already available
    except ImportError:
        pass
    pip = str(_FASTAPI_DIR / "bin" / "pip")
    if not os.path.exists(pip):
        return
    try:
        print("[startup] numpy not found in venv — installing...", flush=True)
        r = subprocess.run([pip, "install", "--quiet", "numpy"],
                           capture_output=True, timeout=180)
        if r.returncode == 0:
            print("[startup] numpy installed successfully", flush=True)
        else:
            print(f"[startup] numpy install failed: {r.stderr.decode(errors='replace')[:200]}", flush=True)
    except Exception as e:
        print(f"[startup] numpy install error: {e}", flush=True)


def _ensure_sstv():
    """SSTV用のライブラリを venv へ pip 導入(無ければ)。起動時・UpdatePi後に呼ばれる。
    送信=pysstv(エンコード専用, PyPI)。受信デコード=colaclanth/sstv の CLI(VIS自動判定+スラント補正)。
    ※PyPIの "sstv"(0.2.0)は CLI の無い別物なので使わない。GitHub から入れて `bin/sstv` を得る。
      CLI は WAV 読込に soundfile=libsndfile を使う。"""
    pip = str(_FASTAPI_DIR / "bin" / "pip")
    # --- 送信用 pysstv/Pillow ---
    need = []
    try:
        import pysstv  # noqa: F401
        from PIL import Image  # noqa: F401
    except ImportError:
        need += ["pysstv", "Pillow"]
    if need and os.path.exists(pip):
        try:
            print(f"[startup] installing {need} ...", flush=True)
            subprocess.run([pip, "install", "--quiet", *need], capture_output=True, timeout=600)
        except Exception as e:
            print(f"[startup] pysstv install error: {e}", flush=True)

    # --- 受信デコード CLI(colaclanth/sstv, GitHub)。bin/sstv が無ければ入れる ---
    sstv_cli = str(_FASTAPI_DIR / "bin" / "sstv")
    if not os.path.exists(sstv_cli) and os.path.exists(pip):
        # 先に libsndfile を確保(無いと CLI が起動失敗し builtin に落ちる)。sudo -n apt(NOPASSWD)。
        try:
            import ctypes.util
            if ctypes.util.find_library("sndfile") is None:
                print("[startup] installing libsndfile1 via apt...", flush=True)
                subprocess.run(["sudo", "-n", "apt-get", "-o", "DPkg::Lock::Timeout=120",
                                "install", "-y", "libsndfile1"], capture_output=True, timeout=300)
        except Exception as e:
            print(f"[startup] libsndfile1 install skipped: {e}", flush=True)
        try:
            # 誤パッケージ(PyPI sstv)が入っていれば除去してから git 版を入れる。
            subprocess.run([pip, "uninstall", "-y", "sstv"], capture_output=True, timeout=120)
            print("[startup] installing colaclanth/sstv decoder CLI from git...", flush=True)
            r = subprocess.run([pip, "install", "--quiet",
                                "git+https://github.com/colaclanth/sstv.git"],
                               capture_output=True, timeout=600)
            print(f"[startup] sstv CLI install rc={r.returncode}"
                  + ("" if r.returncode == 0 else f" err={r.stderr.decode(errors='replace')[:200]}"),
                  flush=True)
        except Exception as e:
            print(f"[startup] sstv CLI install error: {e}", flush=True)


def _ensure_minimodem():
    """minimodem が無ければ apt で導入。起動時・UpdatePi(api.py更新)後に呼ばれる (RTTY用)。
    sudoers で /usr/bin/apt-get * を NOPASSWD 許可済みなので sudo -n で入る。"""
    import shutil
    if shutil.which("minimodem"):
        return
    try:
        print("[startup] minimodem not found — installing via apt...", flush=True)
        r = subprocess.run(
            ["sudo", "-n", "apt-get", "-o", "DPkg::Lock::Timeout=120", "install", "-y", "minimodem"],
            capture_output=True, timeout=300)
        if r.returncode == 0 and shutil.which("minimodem"):
            print("[startup] minimodem installed", flush=True)
        else:
            print(f"[startup] minimodem install failed: {r.stderr.decode(errors='replace')[:200]}", flush=True)
    except Exception as e:
        print(f"[startup] minimodem install error: {e}", flush=True)


# ── RTTY (minimodem) ─────────────────────────────────────────────────────────
# RTTY は Pi 側の minimodem(GPL-3.0, apt) で送受信する。アプリはテキストだけをやり取りし、
# 変復調は minimodem が担う(FT8 の mfsk-decode と同じ構図)。CI-V 直結では使わず Pi 経由専用。
class RttyTxRequest(BaseModel):
    text: str
    baud: float = 45.45
    mark: int = 2125
    space: int = 2295


@app.post("/radio/rtty/tx")
def rtty_tx(req: RttyTxRequest):
    """RTTY送信: minimodem でテキストを AFSK(Baudot) の WAV ファイルに生成し、PTT(T 1)→aplay→PTT(T 0)。
    ※ minimodem --tx -f -(stdout) はパイプに WAV を書けない(サイズ確定に seek が要る)ため、
    一時 WAV ファイルに書いてから aplay する。送信完了までブロックして返す。"""
    import shutil, tempfile
    global _rtty_tx_active
    text = (req.text or "").strip()
    if not text:
        raise HTTPException(status_code=400, detail="empty text")
    if not shutil.which("minimodem"):
        _ensure_minimodem()
        if not shutil.which("minimodem"):
            raise HTTPException(status_code=503, detail="minimodem not installed")
    _load_alsa_devices()  # Android の FT8 画面で指定した ALSA デバイスを反映
    fd, wav = tempfile.mkstemp(suffix=".wav", prefix="rtty_tx_")
    os.close(fd)
    try:
        # minimodem は STDIN からテキストを読み、-f <file> に AFSK 音声(WAV)を書く
        gen = subprocess.run(
            ["minimodem", "--tx", "--baudot", "--stopbits", "1.5",
             "-M", str(int(req.mark)), "-S", str(int(req.space)), "-f", wav, str(float(req.baud))],
            input=(text + "\n").encode("ascii", "replace"),
            capture_output=True, timeout=60)
        if gen.returncode != 0 or not os.path.getsize(wav):
            raise HTTPException(status_code=500,
                                detail=f"minimodem tx failed: {gen.stderr.decode(errors='replace')[:200]}")
        # SPK音声ストリーム(audio_tx)が再生デバイスを握っているため解放させる。
        # 先にフラグを立ててから kill することで audio_tx 側の aplay 自動再起動を抑止する。
        _rtty_tx_active = True
        subprocess.run(["pkill", "-9", "aplay"], capture_output=True)
        time.sleep(0.3)  # audio_tx が再起動を諦め、再生デバイスが解放されるのを待つ
        rigctl_cmd("T 1")
        time.sleep(0.3)
        try:
            ap = subprocess.run(["aplay", "-D", _alsa_playback_dev, wav],
                                capture_output=True, timeout=120)
            if ap.returncode != 0:
                err = ap.stderr.decode(errors="replace")[:200]
                print(f"[rtty_tx] aplay failed rc={ap.returncode} err={err!r}", flush=True)
                raise HTTPException(status_code=500, detail=f"aplay failed: {err}")
        finally:
            rigctl_cmd("T 0")
    except HTTPException:
        raise
    except Exception as e:
        print(f"[rtty_tx] error: {e}", flush=True)
        raise HTTPException(status_code=500, detail=str(e))
    finally:
        _rtty_tx_active = False  # 送信完了: audio_tx の SPK 再生再開を許可
        try: os.remove(wav)
        except Exception: pass
    return {"status": "ok"}


# SSTV 送信中の印。受信音の配信は別プロセス(音声用ポート)のこともあるので、ファイルで知らせる。
# 中身は「いつまで有効か」。送信の途中で API が落ちても、時間が過ぎれば無効になる
_SSTV_TX_FLAG = "/tmp/wifirig_sstv_tx_until"


def _sstv_tx_mark(sec: float):
    try:
        if sec > 0:
            with open(_SSTV_TX_FLAG + ".new", "w") as f:
                f.write(str(time.time() + sec))
            os.replace(_SSTV_TX_FLAG + ".new", _SSTV_TX_FLAG)
        else:
            os.remove(_SSTV_TX_FLAG)
    except Exception:
        pass


def _sstv_tx_now() -> bool:
    try:
        with open(_SSTV_TX_FLAG) as f:
            return 0 < float(f.read()) - time.time() < 400
    except Exception:
        return False


def _sstv_encoder_cls(mode: str):
    """モード名から pysstv エンコーダクラスを返す(既定 Robot36)。"""
    from pysstv.color import (Robot36, MartinM1, MartinM2,
                              ScottieS1, ScottieS2, ScottieDX)
    return {
        "Robot36": Robot36, "MartinM1": MartinM1, "MartinM2": MartinM2,
        "ScottieS1": ScottieS1, "ScottieS2": ScottieS2, "ScottieDX": ScottieDX,
    }.get(mode, Robot36)


@app.post("/radio/sstv/tx")
def sstv_tx(image_b64: str = Form(...), mode: str = Form("Robot36")):
    """SSTV送信: base64画像を pysstv で音声(WAV)にエンコードし、PTT(T 1)→aplay→PTT(T 0)で送出する。
    RTTY送信と同じ音声経路(aplay + rigctld PTT)。リグは事前にFMまたはSSBにしておくこと。
    ※画像(F3F/J3F)の電波型式が免許に含まれていることが前提。送信完了までブロックして返す。"""
    import base64, io, tempfile, wave
    global _rtty_tx_active, tx_in_progress
    if tx_in_progress or _ft8_tx_active or _rtty_tx_active:
        raise HTTPException(status_code=409, detail="TX in progress")
    began = False
    _ensure_sstv()
    try:
        from PIL import Image
    except ImportError:
        raise HTTPException(status_code=503, detail="pysstv/Pillow not installed (run Update Pi)")
    try:
        raw = base64.b64decode(image_b64)
        img = Image.open(io.BytesIO(raw)).convert("RGB")
    except Exception as e:
        head = image_b64[:24] if isinstance(image_b64, str) else "?"
        print(f"[sstv_tx] bad image: {e} (b64len={len(image_b64) if image_b64 else 0} head={head!r})", flush=True)
        raise HTTPException(status_code=400, detail=f"bad image: {e}")
    enc_cls = _sstv_encoder_cls(mode)
    # エンコーダ本来の解像度にリサイズする。pysstv の MartinM2 は WIDTH=160 なので、320に
    # リサイズすると左160列(画像の左半分)しかエンコードされず右半分が送られない。
    # 各クラスの WIDTH/HEIGHT を使えば全モードで全内容が正しく送られる。
    w = getattr(enc_cls, "WIDTH", 320)
    h = getattr(enc_cls, "HEIGHT", 240 if enc_cls.__name__ == "Robot36" else 256)
    img = img.resize((int(w), int(h)))
    _load_alsa_devices()
    fd, wav = tempfile.mkstemp(suffix=".wav", prefix="sstv_tx_")
    os.close(fd)
    try:
        enc_cls(img, 48000, 16).write_wav(wav)   # samples_per_sec=48000, bits=16
        if not os.path.getsize(wav):
            raise HTTPException(status_code=500, detail="sstv encode produced empty wav")
        with wave.open(wav, "rb") as wf:
            sec = wf.getnframes() / wf.getframerate()
        if tx_in_progress or _ft8_tx_active or _rtty_tx_active:   # 画像を音にしている間に、ほかの送信が始まった
            raise HTTPException(status_code=409, detail="TX in progress")
        # 送信中の印を付けて、周波数・モードなどの問い合わせ(poll_rig)を止める。以前は SSTV だけ止めていなかった。
        began = True
        _rtty_tx_active = True
        tx_in_progress = True
        radio_cache["tx"] = True
        _sstv_tx_mark(sec + 15)
        # SPK音声ストリーム(audio_tx)の aplay を止めて再生デバイスを解放(RTTY送信と同じ)。
        subprocess.run(["pkill", "-9", "aplay"], capture_output=True)
        # 受信音の取り込みも止める(DEC ON・SPK ON の時など)。同じ USB で録音と再生が重なり、送信が途切れることがある。
        # 送信が終わればアプリがつなぎ直す
        subprocess.run(["pkill", "-9", "arecord"], capture_output=True)
        subprocess.run(["pkill", "-9", "-f", "^ffmpeg .*-f alsa"], capture_output=True)
        time.sleep(0.3)
        rigctl_cmd("T 1")
        time.sleep(0.3)
        try:
            ap = subprocess.run(["aplay", "-D", _alsa_playback_dev, wav],
                                capture_output=True, timeout=300)
            if ap.returncode != 0:
                err = ap.stderr.decode(errors="replace")[:200]
                print(f"[sstv_tx] aplay failed rc={ap.returncode} err={err!r}", flush=True)
                raise HTTPException(status_code=500, detail=f"aplay failed: {err}")
        finally:
            rigctl_cmd("T 0")
    except HTTPException:
        raise
    except Exception as e:
        print(f"[sstv_tx] error: {e}", flush=True)
        raise HTTPException(status_code=500, detail=str(e))
    finally:
        if began:
            _sstv_tx_mark(0)
            radio_cache["tx"] = False
            tx_in_progress = False
            _rtty_tx_active = False
        try: os.remove(wav)
        except Exception: pass
    return {"status": "ok", "mode": mode}


# ══════════ SSTV 受信(デコード) ════════════════════════════════════════════════
# 共有キャプチャ(_mgr_sub, 12kHz)の音声をデコードして画像を復元する。VISコードでモード自動判別。
# numpy だけで自己完結(外部ビルド不要)。※実電波での検証・調整が必要な best-effort 実装。
_SSTV_RX_DIR = _HOME_DIR / "sstv_rx"
_sstv_rx_running = False
_sstv_rx_thread: "threading.Thread | None" = None
_sstv_rx_status = "stopped"
_sstv_rx_lock = threading.Lock()   # 連打(同時POST)による二重起動を防ぐ
_SSTV_RX_RATE = 12000
# VIS → (name, width, height, kind, pixel_sec)
_SSTV_VIS = {
    0x2C: ("MartinM1",  320, 256, "martin",  0.0004576),
    0x28: ("MartinM2",  320, 256, "martin",  0.0002288),
    0x3C: ("ScottieS1", 320, 256, "scottie", 0.0004320),
    0x38: ("ScottieS2", 320, 256, "scottie", 0.0002752),
    0x08: ("Robot36",   320, 240, "robot36", 0.000275),
}


def _sstv_instfreq(x, sr):
    """解析信号(FFT Hilbert)から瞬時周波数[Hz]を返す。"""
    import numpy as np
    x = x.astype(np.float64)
    x = x - x.mean()
    n = len(x)
    if n < 4:
        return np.zeros(n)
    X = np.fft.fft(x)
    h = np.zeros(n)
    h[0] = 1.0
    if n % 2 == 0:
        h[n // 2] = 1.0; h[1:n // 2] = 2.0
    else:
        h[1:(n + 1) // 2] = 2.0
    a = np.fft.ifft(X * h)
    ph = np.unwrap(np.angle(a))
    f = np.diff(ph) / (2 * np.pi) * sr
    return np.concatenate([f[:1], f])


def _sstv_find_vis(freq, sr):
    """freq 配列内から VIS ヘッダを探す。見つかれば (vis_code, data_start_index) を返す。
    リーダ 1900Hz ~300ms → 1200Hz ~10ms → 1900Hz ~300ms → スタート 1200Hz 30ms →
    7データ+パリティ+ストップ(各30ms, 1300Hz=0 / 1100Hz=1)。"""
    import numpy as np
    bit = int(0.030 * sr)
    lead = int(0.300 * sr)
    i = 0
    n = len(freq)
    end = n - (lead + bit * 12)
    step = max(1, int(0.005 * sr))
    while i < end:
        seg = freq[i:i + lead]
        if seg.size and abs(np.median(seg) - 1900) < 60:   # リーダ(1900Hz)検出
            p = i + lead
            # 1200Hz ブレイク(~10ms)を飛ばして2つ目のリーダ or スタートビットを探す
            # 実装簡略化: リーダ直後 ~320ms のスタートビット(1200Hz,30ms)を探す
            j = p
            found = -1
            jend = min(n - bit * 11, p + int(0.4 * sr))
            while j < jend:
                if abs(np.median(freq[j:j + bit]) - 1200) < 60:
                    found = j; break
                j += step
            if found > 0:
                ds = found + bit   # スタートビット後=データ先頭
                bits = []
                for b in range(8):   # 7データ+パリティ
                    # ビット中央50%だけを median(境界のにじみ/遷移を除外して誤読を減らす)。
                    c = ds + b * bit + bit // 4
                    seg2 = freq[c:c + bit // 2]
                    m = np.median(seg2) if seg2.size else 1200.0
                    bits.append(1 if m < 1200 else 0)   # 1100Hz=1,1300Hz=0
                code = 0
                for b in range(7):
                    code |= (bits[b] << b)
                # 偶数パリティ検証: 7データの1の個数とパリティビットの偶奇が一致すること。
                # これで M2(0x28)↔Robot36(0x08) のような1ビット誤読を弾ける(誤モードで半分化を防ぐ)。
                parity_ok = (sum(bits[0:7]) % 2) == bits[7]
                if parity_ok and code in _SSTV_VIS:
                    return code, ds + 9 * bit   # ストップビット後=画像開始(概算)
            i = p
        i += step
    return None


def _sstv_decode_image(freq, sr, vis):
    """VIS で判明したモードに従い freq から画像(PIL Image)を復元する。
    スラント補正: 1200Hz同期パルスの間隔から実際の行周期(サンプル)を測り、各行を再アンカーする。"""
    import numpy as np
    from PIL import Image
    name, w, h, kind, px = _SSTV_VIS[vis]

    # モードごとのタイミング(秒)と、行頭から同期パルスまでの時間 sync_in_line。
    if kind == "martin":
        sync, porch = 0.004862, 0.000572; scan = px * w
        line = sync + 3 * (porch + scan) + porch; sync_in_line = 0.0
    elif kind == "scottie":
        sync, sep = 0.009, 0.0015; scan = px * w
        line = sep + scan + sep + scan + sync + sep + scan
        sync_in_line = sep + scan + sep + scan   # G,Bの後に同期が来る
    else:  # robot36(Y輝度=グレースケール。色は後日)
        sync, porch = 0.009, 0.003; yscan = 0.088
        line = sync + porch + yscan + 0.006 + 0.044; sync_in_line = 0.0

    # --- スラント/形状補正: 1200Hz同期パルスを検出し、(1)実際の行周期を測り (2)各行を最寄りの
    #     実同期パルスへ吸着(行ごとリシンク)する。外挿だけだと誤差が積もって斜め/形崩れになるため。
    #     同期中心は「パルス中央」なので、行頭=中心 - (行頭→同期までの時間 + 同期半幅)。
    nom = line * sr
    period = nom
    half = sync_in_line * sr + sync * sr / 2.0   # 同期中心から行頭までのサンプル数
    centers = None
    c0 = None
    try:
        idx = np.where(freq < 1350)[0]
        if idx.size > 4:
            groups = np.split(idx, np.where(np.diff(idx) > int(0.004 * sr))[0] + 1)
            cs = [float(g.mean()) for g in groups if g.size >= int(0.003 * sr)]
            if len(cs) >= 5:
                arr = np.array(cs)
                diffs = np.diff(arr)
                good = diffs[(diffs > 0.7 * nom) & (diffs < 1.3 * nom)]
                if good.size:
                    period = float(np.median(good))
                centers = arr
                c0 = float(arr[0])   # 行0の同期中心
    except Exception:
        pass
    if c0 is None:
        c0 = half   # 同期が拾えないときは freq 先頭を行0の同期とみなしフォールバック

    def line_start_for(y):
        """行 y の行頭サンプル。期待位置 c0+y*period に最も近い実同期へ吸着(±0.4周期内)。"""
        expect = c0 + y * period
        anchor = expect
        if centers is not None:
            j = int(np.searchsorted(centers, expect))
            for k in (j - 1, j):
                if 0 <= k < len(centers) and abs(centers[k] - expect) < 0.4 * period:
                    if abs(centers[k] - expect) < abs(anchor - expect) or anchor == expect:
                        anchor = float(centers[k])
        return anchor - half

    def samp(line_start, offset_sec, seg_sec, count):
        """行頭サンプル line_start から offset_sec 後を先頭に、seg_sec を count 分割でサンプル。"""
        out = np.empty(count, dtype=np.float64)
        base = line_start + offset_sec * sr
        step = seg_sec * sr / count
        for k in range(count):
            c = int(base + (k + 0.5) * step)
            c = min(max(c, 0), len(freq) - 1)
            out[k] = freq[c]
        return np.clip((out - 1500.0) / 800.0 * 255.0, 0, 255).astype(np.uint8)

    img = np.zeros((h, w, 3), dtype=np.uint8)
    for y in range(h):
        ls = line_start_for(y)   # この行の先頭サンプル(行ごとリシンク済み)
        if kind == "martin":
            for ci, comp in enumerate((1, 2, 0)):   # G,B,R
                img[y, :, comp] = samp(ls, sync + ci * (porch + scan) + porch, scan, w)
        elif kind == "scottie":
            img[y, :, 1] = samp(ls, sep, scan, w)                                   # G
            img[y, :, 2] = samp(ls, sep + scan + sep, scan, w)                      # B
            img[y, :, 0] = samp(ls, sep + scan + sep + scan + sync + sep, scan, w)  # R
        else:  # robot36
            lum = samp(ls, sync + porch, yscan, w)
            img[y, :, 0] = lum; img[y, :, 1] = lum; img[y, :, 2] = lum
    return Image.fromarray(img, "RGB")


def _sstv_measure_rate(pcm_int16, sr, nominal_line_sec):
    """1200Hz同期パルスの実間隔から、送受クロック差を補正する実効サンプルレートを返す。
    CLIは自動スラント補正を持たないので、WAVのレート表記をこの値にすると時間軸が合い傾きが消える。
    測れない/範囲外は sr をそのまま返す。"""
    try:
        import numpy as np
        nom = nominal_line_sec * sr
        freq = _sstv_instfreq(pcm_int16.astype(np.float64), sr)
        idx = np.where(freq < 1350)[0]
        groups = np.split(idx, np.where(np.diff(idx) > int(0.004 * sr))[0] + 1) if idx.size else []
        centers = [float(g.mean()) for g in groups if g.size >= int(0.003 * sr)]
        diffs = np.diff(np.array(centers)) if len(centers) >= 2 else np.array([])
        good = diffs[(diffs > 0.85 * nom) & (diffs < 1.15 * nom)] if diffs.size else np.array([])
        if good.size < 5:
            return sr
        eff = sr * (float(np.median(good)) / nom)   # 実効レート = sr × (実周期/公称周期)
        if abs(eff - sr) / sr > 0.06:               # ±6%超は誤検出とみなし補正しない
            return sr
        return eff
    except Exception:
        return sr


def _sstv_decode_with_lib(pcm_int16, sr, nominal_line_sec=None):
    """sstv デコーダ(colaclanth/sstv)を *別プロセスのCLI* として呼び、PCM をデコードして PIL Image を返す。
    RTTY(minimodem)/direwolf と同じく「音声WAVを外部プログラムに渡して結果を受け取る」方式。
    import せずサブプロセス起動なので GPL が api.py 側に及ばない。CLI未導入/失敗時は None。
    nominal_line_sec を渡すと同期パルスからクロック差を測り、WAVのレート表記を補正してスラントを除去する。"""
    import wave, tempfile, os as _os, shutil
    from PIL import Image
    sstv_bin = str(_FASTAPI_DIR / "bin" / "sstv")
    if not os.path.exists(sstv_bin):
        sstv_bin = shutil.which("sstv")
    if not sstv_bin:
        print("[sstv_rx] sstv CLI not found", flush=True)
        return None
    # スラント補正: 同期パルス間隔から実効レートを求め、WAVヘッダのレートに使う(音声自体は変えない)。
    wav_rate = sr
    if nominal_line_sec:
        eff = _sstv_measure_rate(pcm_int16, sr, nominal_line_sec)
        if abs(eff - sr) > 0.5:
            wav_rate = eff
            print(f"[sstv_rx] slant-correct: sr {sr} -> {eff:.1f} ({(eff/sr-1)*1e6:.0f}ppm)", flush=True)
    d = tempfile.mkdtemp(prefix="sstv_")
    wav = _os.path.join(d, "in.wav")
    png = _os.path.join(d, "out.png")
    master = slave = None
    try:
        with wave.open(wav, "wb") as wf:
            wf.setnchannels(1); wf.setsampwidth(2); wf.setframerate(int(round(wav_rate)))
            wf.writeframes(pcm_int16.astype("<i2").tobytes())
        # sstv CLI は os.get_terminal_size() を使うため、TTYが無い(サービス/サブプロセス)と
        # OSError(Inappropriate ioctl)で落ちる。擬似端末(pty)を stdout/stderr に渡して回避する。
        import pty, threading
        master, slave = pty.openpty()
        try:
            import fcntl, termios, struct
            fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 24, 80, 0, 0))
        except Exception:
            pass
        def _drain(fd):
            try:
                while _os.read(fd, 4096):
                    pass
            except Exception:
                pass
        th = threading.Thread(target=_drain, args=(master,), daemon=True)
        th.start()
        rc = subprocess.run([sstv_bin, "-d", wav, "-o", png],
                            stdout=slave, stderr=slave, timeout=180).returncode
        _os.close(slave); slave = None   # master 側に EOF を送って drain を終わらせる
        if rc != 0 or not os.path.exists(png):
            print(f"[sstv_rx] sstv CLI failed rc={rc}", flush=True)
            return None
        im = Image.open(png); im.load()   # ファイル削除前に読み切る
        return im
    except Exception as e:
        print(f"[sstv_rx] sstv CLI error: {e}", flush=True)
        return None
    finally:
        for fd in (slave, master):
            if fd is not None:
                try: _os.close(fd)
                except Exception: pass
        try: shutil.rmtree(d, ignore_errors=True)
        except Exception: pass


def _sstv_clean_header(vis, sr):
    """雑音のない SSTV のヘッダ(リーダ + VIS)の音を作る"""
    import numpy as np
    bits = [(vis >> i) & 1 for i in range(7)]
    bits.append(sum(bits) % 2)
    seq = [(1900, 0.3), (1200, 0.01), (1900, 0.3), (1200, 0.03)]
    seq += [(1100 if b else 1300, 0.03) for b in bits] + [(1200, 0.03)]
    f = np.concatenate([np.full(int(round(t * sr)), float(hz)) for hz, t in seq])
    return (8000 * np.sin(2 * np.pi * np.cumsum(f) / sr)).astype(np.int16)


def _sstv_still_sending(pcm_int16, sr):
    """音声の最後の約4秒に、SSTV の行の合図(1200Hz の同期パルス)が一定の間隔で続いているか。
    続いていれば、その画像はまだ送信中。スケルチが開いた雑音では一定の間隔にならないので False になる。"""
    import numpy as np
    x = pcm_int16[-int(4.2 * sr):].astype(np.float64)
    if len(x) < sr:
        return False
    # 1200Hz 付近の強さを 1500-2300Hz(画像)の強さと比べる。瞬時周波数より雑音に強い
    n = int(0.005 * sr); t = np.arange(len(x)) / sr; win = np.hanning(n); win /= win.sum()
    def band(f):
        return np.abs(np.convolve(x * np.exp(-2j * np.pi * f * t), win, "same"))
    sync = band(1200.0)
    other = np.maximum.reduce([band(f) for f in (1550.0, 1750.0, 1950.0, 2150.0, 2350.0)])
    on = np.concatenate([[0], (sync > other).astype(np.int8), [0]])
    d = np.diff(on)
    st = np.where(d == 1)[0]; en = np.where(d == -1)[0]
    w = (en - st) / sr
    c = (st + en)[(w > 0.0025) & (w < 0.016)] / 2.0 / sr
    for _name, px_w, _h, kind, px in _SSTV_VIS.values():
        if kind == "martin":
            line = 0.004862 + 3 * (0.000572 + px * px_w) + 0.000572
        elif kind == "scottie":
            line = 0.009 + 3 * 0.0015 + 3 * (px * px_w)
        else:
            line = 0.009 + 0.003 + 0.088 + 0.006 + 0.044   # robot36
        if len(c) < 4:
            continue
        # 行の長さで割った余りがそろうパルスを数える。4分の3以上の行にあれば送信中。
        # 相手の時計のずれ(±0.6%)も見る。偶然そろう数(雑音のパルスが多いとき)より十分多いこと
        for k in np.linspace(0.994, 1.006, 13):
            lk = line * k
            ph = (c / lk) % 1.0
            tol = 0.0025 / lk
            best = int((np.abs((ph[:, None] - ph[None, :] + 0.5) % 1.0 - 0.5) < tol).sum(axis=1).max())
            if best >= 0.75 * len(x) / sr / lk and best >= 4 * (len(c) * 2 * tol) + 1:
                return True
    return False


def _sstv_rx_loop():
    """共有キャプチャ(12kHz)を購読し、VIS検出→必要長の音声を集めてデコード→PNG保存。"""
    global _sstv_rx_running, _sstv_rx_status
    try:
        import numpy as np  # noqa: F401
    except ImportError:
        _sstv_rx_status = T("numpy未導入", "numpy not installed"); _sstv_rx_running = False; return
    _ensure_sstv()
    _SSTV_RX_DIR.mkdir(parents=True, exist_ok=True)
    import numpy as np
    _load_alsa_devices()   # キャプチャのALSAデバイスを反映(FT8/RTTYと同様。未設定だと音が取れない)
    _mgr_sub.ensure(str(_SSTV_RX_RATE))
    sid, q = _mgr_sub.subscribe(maxsize=1024)
    buf = np.zeros(0, dtype=np.int16)
    maxbuf = _SSTV_RX_RATE * 8   # VIS探索用の先読みバッファ(8秒)
    last_scan = 0.0
    chunk_count = 0
    _sstv_rx_status = T("listening(音声待ち)", "listening (waiting for audio)")
    err_count = 0
    last_err = ""
    cap_fail = 0
    while _sstv_rx_running:
        try:
            try:
                chunk = q.get(timeout=1.0)
            except Exception:
                if _sstv_tx_now():       # 自分が SSTV を送信中。終わってから取り込みを再開する
                    _sstv_rx_status = T("SSTV送信中(受信は休み)", "SSTV transmitting (RX paused)")
                    continue
                # 音声チャンクが来ない=キャプチャ未供給。プロセスの生死を状態に反映。
                alive = bool(_mgr_sub.proc and _mgr_sub.proc.poll() is None)
                if alive:
                    cap_fail = 0
                    _sstv_rx_status = T(f"listening(音声待ち chunks={chunk_count})", f"listening (waiting for audio, chunks={chunk_count})")
                else:
                    # proc が None/死亡 = キャプチャ起動できず。連打で残留した arecord/sox が
                    # デバイスを占有している場合があるので、数回失敗したら掃除してから起動し直す。
                    cap_fail += 1
                    _sstv_rx_status = T(f"listening(キャプチャ再起動 {cap_fail})", f"listening (restarting capture {cap_fail})")
                    try: _mgr_sub.unsubscribe(sid)
                    except Exception: pass
                    if cap_fail >= 3:
                        subprocess.run(["pkill", "-9", "arecord"], capture_output=True)
                        subprocess.run(["pkill", "-9", "sox"], capture_output=True)
                        time.sleep(0.5)
                        cap_fail = 0
                    _load_alsa_devices()
                    try:
                        _mgr_sub.ensure(str(_SSTV_RX_RATE)); sid, q = _mgr_sub.subscribe(maxsize=1024)
                    except Exception:
                        pass
                continue
            chunk_count += 1
            arr = np.frombuffer(chunk, dtype=np.int16)
            buf = np.concatenate([buf, arr])
            # 音声レベル(RMS)。音がPiに届いているかの判別用にステータスへ出す。
            rms = int(np.sqrt(np.mean(arr.astype(np.float64) ** 2))) if arr.size else 0
            if len(buf) <= maxbuf:
                _sstv_rx_status = f"listening lvl={rms}"
                continue
            now = time.time()
            if now - last_scan < 1.5:        # VIS探索(重い)は1.5秒ごとに間引く
                buf = buf[-maxbuf:]; continue
            last_scan = now
            try:
                freq = _sstv_instfreq(buf.astype(np.float64), _SSTV_RX_RATE)
                hit = _sstv_find_vis(freq, _SSTV_RX_RATE)
                # 復調した周波数範囲(診断用): SSTV音(1100-2300Hz)がちゃんと復調できているか
                fin = freq[(freq > 500) & (freq < 3000)]
                if fin.size:
                    f10, f50, f90 = (int(np.percentile(fin, 10)), int(np.percentile(fin, 50)), int(np.percentile(fin, 90)))
                else:
                    f10 = f50 = f90 = 0
            except Exception as e:
                print(f"[sstv_rx] vis scan error: {e}", flush=True)
                _sstv_rx_status = f"listening lvl={rms}"; buf = buf[-maxbuf:]; continue
            if hit:
                vis, ds = hit
                name, w, h, kind, px = _SSTV_VIS[vis]
                # 実際の1行所要時間からモードごとの画像長を算出(固定0.5s/行だとM2等で大きくズレる)。
                if kind == "martin":
                    line_sec = 0.004862 + 3 * (0.000572 + px * w) + 0.000572
                elif kind == "scottie":
                    line_sec = 0.009 + 3 * 0.0015 + 3 * (px * w)
                else:  # robot36
                    line_sec = 0.009 + 0.003 + 0.088 + 0.006 + 0.044   # 150ms
                img_sec = line_sec * h + 2.0           # 表示%用(検出モードの目安)
                # 収集長を検出モードに依存させない: VIS判定は誤りうる(M2(0x28)を1ビット誤読して
                # Robot36(0x08)にする等)。モードで短く切ると実体が長いモードで画像が半分になる。
                # そこで最長モード(MartinM1 ~114s)分まで確保し、送信が途切れ(無音)たら早期終了する。
                # 真のモード判定と復号は CLI が行うので、多めに集めても問題ない。
                MAX_IMG_SEC = 118.0
                need = ds + int(MAX_IMG_SEC * _SSTV_RX_RATE)
                disp_need = ds + int(img_sec * _SSTV_RX_RATE)   # 進捗%の分母(目安)
                # 画像1枚分 + 1秒たまったら、行の合図がまだ続いているかを1秒ごとに見る。続いていなければ
                # そこで区切る。以前は「3秒の無音」か最長の118秒まで待っていたので、スケルチが開いていると
                # 99% のまま1分以上止まって見えた。
                next_check = ds + int((line_sec * h + 1.0) * _SSTV_RX_RATE)
                _sstv_rx_status = f"decoding {name} 0%"
                stall = 0; quiet = 0
                while _sstv_rx_running and len(buf) < need:
                    try:
                        arr2 = np.frombuffer(q.get(timeout=2.0), dtype=np.int16)
                        buf = np.concatenate([buf, arr2])
                        stall = 0
                        r2 = np.sqrt(np.mean(arr2.astype(np.float64) ** 2)) if arr2.size else 0.0
                        if r2 < 300:                    # 無信号レベル=送信終了の可能性
                            quiet += int(arr2.size)
                            if quiet > 3 * _SSTV_RX_RATE:   # 3秒連続で無音→送信終了とみなし収集終了
                                break
                        else:
                            quiet = 0
                        if len(buf) >= next_check:
                            if not _sstv_still_sending(buf, _SSTV_RX_RATE):
                                break
                            next_check = len(buf) + _SSTV_RX_RATE
                        pct = int(100 * len(buf) / max(disp_need, 1))
                        _sstv_rx_status = f"decoding {name} {min(pct, 99)}%"
                    except Exception:
                        # 一時的な途切れでは打ち切らない。10秒(=5回)途絶えたらキャプチャ停止とみなす。
                        stall += 1
                        if stall >= 5:
                            break
                _sstv_rx_status = T(f"making image {name}(画像を作成中)", f"making image {name}")
                try:
                    # sstv ライブラリ(VIS自動判定)で buf 全体をデコード。CLIの行ごと同期補正は
                    # 約1%までしか効かず2%以上のクロック差で傾くため、line_sec を渡して同期パルス
                    # 間隔から実効レートを測りWAVレート表記を補正する(大きなずれのスラントを除去)。
                    im = _sstv_decode_with_lib(buf, _SSTV_RX_RATE, nominal_line_sec=line_sec)
                    how = "lib"
                    if im is None:
                        # CLI が雑音でヘッダ(VIS)を読み違えると失敗する。方式はもう分かっているので、
                        # きれいなヘッダを付け直してもう一度試す(これがないと Robot36 が白黒になる)
                        im = _sstv_decode_with_lib(
                            np.concatenate([_sstv_clean_header(vis, _SSTV_RX_RATE), buf[ds:]]),
                            _SSTV_RX_RATE, nominal_line_sec=line_sec)
                    if im is None:   # ライブラリ不可/失敗 → 自作デコーダにフォールバック
                        freq = _sstv_instfreq(buf.astype(np.float64), _SSTV_RX_RATE)
                        im = _sstv_decode_image(freq[ds:], _SSTV_RX_RATE, vis)
                        how = "builtin"
                    ts = time.strftime("%Y%m%d_%H%M%S")
                    im.save(str(_SSTV_RX_DIR / f"{ts}_{name}_{how}.png"))
                    print(f"[sstv_rx] decoded {name} ({how}) -> {ts}", flush=True)
                    _sstv_rx_status = f"decoded {name} ({how})"
                except Exception as e:
                    print(f"[sstv_rx] decode error: {e}", flush=True)
                    _sstv_rx_status = f"decode error: {type(e).__name__}"
                buf = np.zeros(0, dtype=np.int16)
            else:
                _sstv_rx_status = f"listening lvl={rms} f={f10}/{f50}/{f90}"
                buf = buf[-maxbuf:]   # VIS未検出 → 直近だけ残す
            err_count = 0
        except Exception as e:
            # 1回の例外ではループを止めず回復。連続多発時のみ停止(理由を状態へ)。
            err_count += 1
            last_err = f"{type(e).__name__}: {e}"
            print(f"[sstv_rx] iter error ({err_count}): {last_err}", flush=True)
            _sstv_rx_status = T(f"listening(回復{err_count}: {type(e).__name__})", f"listening (recovered {err_count}: {type(e).__name__})")
            try:
                buf = buf[-maxbuf:]
            except Exception:
                buf = np.zeros(0, dtype=np.int16)
            if err_count >= 50:
                _sstv_rx_status = T(f"stopped(連続エラー: {last_err})", f"stopped (repeated errors: {last_err})")
                break
            time.sleep(0.1)
            continue
    try: _mgr_sub.unsubscribe(sid)
    except Exception: pass
    _sstv_rx_running = False
    if not _sstv_rx_status.startswith("stopped"):
        _sstv_rx_status = "stopped"


@app.post("/radio/sstv/rx/start")
def sstv_rx_start():
    """SSTV受信デコードを開始(共有キャプチャを購読)。リグはFM/SSBにしておくこと。
    連打(同時POST)で複数スレッドが立たないよう lock + スレッド生存チェックで冪等化。"""
    global _sstv_rx_running, _sstv_rx_thread
    with _sstv_rx_lock:
        if _sstv_rx_running and _sstv_rx_thread is not None and _sstv_rx_thread.is_alive():
            return {"status": "ok", "already": True}
        _sstv_rx_running = True
        _sstv_rx_thread = threading.Thread(target=_sstv_rx_loop, daemon=True)
        _sstv_rx_thread.start()
    return {"status": "ok"}


@app.post("/radio/sstv/rx/stop")
def sstv_rx_stop():
    global _sstv_rx_running
    _sstv_rx_running = False
    return {"status": "ok"}


@app.get("/radio/sstv/rx/list")
def sstv_rx_list():
    """受信済み画像の一覧(新しい順)。"""
    _SSTV_RX_DIR.mkdir(parents=True, exist_ok=True)
    items = []
    for p in sorted(_SSTV_RX_DIR.glob("*.png"), key=lambda x: x.stat().st_mtime, reverse=True)[:100]:
        items.append({"name": p.name, "size": p.stat().st_size, "mtime": int(p.stat().st_mtime)})
    return {"status": _sstv_rx_status, "running": _sstv_rx_running, "images": items}


@app.get("/radio/sstv/rx/image")
def sstv_rx_image(name: str):
    """受信画像PNGを返す。"""
    from fastapi.responses import Response
    # パストラバーサル防止: ファイル名のみ許可
    if "/" in name or ".." in name or not name.endswith(".png"):
        raise HTTPException(status_code=400, detail="bad name")
    p = _SSTV_RX_DIR / name
    if not p.exists():
        raise HTTPException(status_code=404, detail="not found")
    return Response(content=p.read_bytes(), media_type="image/png")


@app.get("/radio/rtty/rx")
def rtty_rx(mark: int = 2125, space: int = 2295, baud: float = 45.45, audio: int = 0):
    """RTTY受信: 共有キャプチャ(_mgr_sub)の PCM を minimodem --rx(Baudot) に WAV で供給して復調し、
    復号テキストと、ウォーターフォール用スペクトラム(1200-3200Hz/20Hz刻み=101点)を
    SSE(text/event-stream)で配信する。FT8 と同じ _mgr_sub を使うので ALSA デバイス競合(busy)が起きない。
    audio=1 のときは受信音 PCM も {"type":"audio","pcm":base64,"rate":RATE} で配信(スマホ再生用)。
    イベント: {"type":"text","text":".."} / {"type":"spectrum","pows":[..101..]} / {"type":"audio",..}"""
    import shutil
    if not shutil.which("minimodem"):
        _ensure_minimodem()
    try:
        import numpy as np
    except Exception:
        np = None
    RATE = 12000  # _mgr_sub の既定レート(FT8と共通)

    def gen():
        _mgr_sub.ensure(str(RATE))
        sid, q = _mgr_sub.subscribe(maxsize=256)
        # PCM(raw) → sox で WAV化 → minimodem。手組みWAVヘッダは libsndfile が嫌うことがあるため、
        # 手動テストで実績のある「WAVパイプ→minimodem -f -」を sox で再現する。
        sox = subprocess.Popen(
            ["sox", "-t", "raw", "-r", str(RATE), "-e", "signed", "-b", "16", "-c", "1",
             "-", "-t", "wav", "-"],
            stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        mm = subprocess.Popen(
            ["minimodem", "--rx", "--baudot", "-q",
             "-M", str(int(mark)), "-S", str(int(space)), "-f", "-", str(float(baud))],
            stdin=sox.stdout, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        try: sox.stdout.close()  # minimodem がread端を所有
        except Exception: pass
        out_q = _queue.Queue(maxsize=256)
        stop = threading.Event()

        def read_text():
            try:
                for raw in iter(mm.stdout.readline, b""):
                    if stop.is_set():
                        break
                    t = raw.decode("utf-8", "replace")
                    if t:
                        try: out_q.put(("text", t), timeout=1)
                        except Exception: pass
            except Exception:
                pass

        def pump():
            acc = bytearray()
            WIN = 512; HOP = 256          # 50%オーバーラップ → 12000/256≈47行/秒(密なウォーターフォール)
            win_fn = np.hanning(WIN) if np is not None else None
            while not stop.is_set():
                try:
                    chunk = q.get(timeout=0.5)
                except _queue.Empty:
                    if _mgr_sub.proc and _mgr_sub.proc.poll() is not None:
                        break
                    continue
                try:
                    sox.stdin.write(chunk); sox.stdin.flush()
                except Exception:
                    break
                if audio:
                    try: out_q.put(("audio", bytes(chunk)), timeout=0.05)
                    except Exception: pass
                if np is not None:
                    acc.extend(chunk)
                    while len(acc) >= WIN * 2:
                        frame = np.frombuffer(bytes(acc[:WIN * 2]), dtype="<i2").astype(np.float64)
                        del acc[:HOP * 2]   # オーバーラップ: hop ぶんだけ進める
                        mag = np.abs(np.fft.rfft(frame * win_fn))
                        pows = []
                        for f in range(1200, 3201, 20):
                            idx = int(round(f * WIN / RATE))
                            if idx >= len(mag): idx = len(mag) - 1
                            pows.append(round(float(mag[idx]), 1))
                        try: out_q.put(("spectrum", pows), timeout=0.1)
                        except Exception: pass
            try: out_q.put(("end", None), timeout=0.5)
            except Exception: pass

        threading.Thread(target=read_text, daemon=True).start()
        t_pump = threading.Thread(target=pump, daemon=True)
        t_pump.start()
        try:
            while True:
                # v4.21: 無期限 get() だと pump が例外で死んだ時にこのワーカーが永久に残る。
                #   1 秒ごとに pump の生存を確認し、死んでいれば終了してワーカーを返す。
                try:
                    typ, val = out_q.get(timeout=1.0)
                except _queue.Empty:
                    if not t_pump.is_alive():
                        break
                    continue
                if typ == "end":
                    break
                if typ == "text":
                    yield f"data: {_json.dumps({'type': 'text', 'text': val})}\n\n"
                elif typ == "audio":
                    import base64
                    yield f"data: {_json.dumps({'type': 'audio', 'rate': RATE, 'pcm': base64.b64encode(val).decode('ascii')})}\n\n"
                else:
                    yield f"data: {_json.dumps({'type': 'spectrum', 'pows': val})}\n\n"
        finally:
            stop.set()
            # 確実に後始末する。terminate(SIGTERM)だと死に損ねた sox/minimodem が
            # セッションごとに残留・蓄積していたため、SIGKILL + wait() で刈り取る。
            try: sox.stdin.close()
            except Exception: pass
            for _p in (mm, sox):   # minimodem→sox の順に kill
                try: _p.kill()
                except Exception: pass
                try: _p.wait(timeout=1)
                except Exception: pass
            _mgr_sub.unsubscribe(sid)
    return StreamingResponse(gen(), media_type="text/event-stream")


@app.post("/ft8/start")
async def ft8_start(resume: bool = False):
    global _ft8_decode_running, _ft8_decode_thread
    # v3.32 fix: clear any leftover TX/CQ/QSO state on every start so opening the FT8 screen
    # never resumes a stale auto-CQ from a previous session. _auto_tx/_cq_auto/_qso are
    # process-global dicts that persist while the Pi keeps running, so a CQ-AUTO left on would
    # otherwise keep transmitting whenever the screen is reopened ("CQ fires by itself").
    # v4.12: SSE再接続(スマホ回線の瞬断)時はアプリが resume=true を送る。進行中のQSO/AUTOを
    # リセットするとPi側のシーケンスが止まる(画面はAUTOのまま何も進まない)ため保持する。
    if not resume:
        _auto_tx["active"] = False
        _cq_auto["active"] = False
        _qso["active"] = False
        try: _acars_stop_internal()   # v4.12: ACARS 受信中なら取込デバイスを返す
        except Exception: pass
    else:
        print(f"[ft8_start] resume: keep qso={_qso.get('active')} auto={_auto_tx.get('active')} cq={_cq_auto.get('active')}")
    if _ft8_decode_running:
        return {"status": "already_running"}
    _ft8_decode_running = True
    _ft8_decode_thread = threading.Thread(target=_ft8_decode_loop, daemon=True)
    _ft8_decode_thread.start()
    return {"status": "started"}


@app.post("/ft8/stop")
async def ft8_stop():
    global _ft8_decode_running
    _ft8_decode_running = False
    return {"status": "stopped"}


@app.post("/ft8/set_depth")
async def ft8_set_depth(depth: int = Query(...), request: Request = None):
    global _ft8_decode_depth
    if depth not in (1, 2, 3):
        raise HTTPException(status_code=400, detail="depth must be 1, 2, or 3")
    _ft8_decode_depth = depth
    return {"depth": depth}


@app.post("/ft8/set_two_stage")
async def ft8_set_two_stage(on: bool = Query(...), request: Request = None):
    """2段デコード(早期=返信用/フル=表示用)の ON/OFF。多局時の返信1サイクル遅延対策。"""
    global _ft8_two_stage
    _ft8_two_stage = on
    print(f"[ft8] two-stage decode = {on}")
    return {"two_stage": on}


@app.post("/ft8/set_ft4")
async def ft8_set_ft4(is_ft4: bool = Query(...), request: Request = None):
    global _ft8_is_ft4
    _ft8_is_ft4 = is_ft4
    print(f"[ft8] FT4 mode = {is_ft4}")
    return {"is_ft4": is_ft4}


@app.post("/ft8/pskreporter")
async def ft8_pskreporter(request: Request):
    """PSKReporter 受信レポート送信の ON/OFF と自局情報(コール/グリッド)設定。"""
    data = await request.json()
    _pskr.configure(bool(data.get("enabled", False)), data.get("call", ""), data.get("grid", ""))
    print(f"[pskr] configure enabled={_pskr.enabled} call={_pskr.call} grid={_pskr.grid}")
    return {"status": "ok", "enabled": _pskr.enabled}


@app.post("/ft8/set_tx_gain")
async def ft8_set_tx_gain(gain: float = Query(...), request: Request = None):
    global _ft8_tx_gain
    _ft8_tx_gain = max(0.1, min(2.0, gain))
    print(f"[ft8] TX gain = {_ft8_tx_gain:.2f}")
    return {"tx_gain": _ft8_tx_gain}


@app.post("/ft8/set_decode_filter")
async def ft8_set_decode_filter(request: Request):
    global _ft8_decode_filter
    data = await request.json()
    freqs = data.get("freqs", [])
    range_hz = int(data.get("range", 60))
    _ft8_decode_filter = [(int(f), range_hz) for f in freqs] if freqs else []
    return {"ok": True, "filter": _ft8_decode_filter}


@app.get("/ft8/all_txt")
def ft8_all_txt(request: Request, lines: int = Query(default=0, ge=0), call: str = Query(default="")):
    """ALL.TXT の内容をプレーンテキストで返す (lines=0: 全件, lines>0: 末尾N行)
    v4.50: call を付けると、そのコールを含む行と送信行だけを対象にする(ファイルは1行ずつ読む)"""
    qkey = request.query_params.get("api_key", "")
    hkey = request.headers.get("X-API-Key", "")
    if API_KEY and not (hmac.compare_digest(qkey or "", API_KEY) or hmac.compare_digest(hkey or "", API_KEY)):
        raise HTTPException(status_code=403, detail="Forbidden")
    p = Path(_ALL_TXT_PATH)
    if not p.exists():
        return PlainTextResponse("")
    if call:
        import collections
        c = call.upper()
        out = collections.deque(maxlen=lines or None)
        with p.open(encoding="utf-8", errors="replace") as f:
            for ln in f:
                if c in ln or " Tx FT" in ln:
                    out.append(ln)
        return PlainTextResponse("".join(out))
    text = p.read_text(encoding="utf-8", errors="replace")
    if lines > 0:
        text = "".join(text.splitlines(keepends=True)[-lines:])
    return PlainTextResponse(text)


@app.delete("/ft8/all_txt")
async def ft8_clear_all_txt(request: Request):
    """ALL.TXT を削除 (クリア)"""
    qkey = request.query_params.get("api_key", "")
    hkey = request.headers.get("X-API-Key", "")
    if API_KEY and not (hmac.compare_digest(qkey or "", API_KEY) or hmac.compare_digest(hkey or "", API_KEY)):
        raise HTTPException(status_code=403, detail="Forbidden")
    Path(_ALL_TXT_PATH).unlink(missing_ok=True)
    return {"status": "ok"}


@app.get("/ft8/decode_debug")
async def ft8_decode_debug(request: Request):
    """最後の jt9 デコード結果（stdout/stderr）を返す。デバッグ用。"""
    qkey = request.query_params.get("api_key", "")
    hkey = request.headers.get("X-API-Key", "")
    if API_KEY and not (hmac.compare_digest(qkey or "", API_KEY) or hmac.compare_digest(hkey or "", API_KEY)):
        raise HTTPException(status_code=403, detail="Forbidden")
    return _ft8_last_decode_info


@app.get("/ft8/rx_msgs", dependencies=[])
async def ft8_rx_msgs(request: Request):
    """FT8デコード結果を SSE ストリームで配信する。"""
    qkey = request.query_params.get("api_key", "")
    hkey = request.headers.get("X-API-Key", "")
    if API_KEY and not (hmac.compare_digest(qkey or "", API_KEY) or hmac.compare_digest(hkey or "", API_KEY)):
        raise HTTPException(status_code=403, detail="Forbidden")

    q: _queue.Queue = _queue.Queue(maxsize=32)
    global _ft8_clients_gone_at
    with _ft8_rx_clients_lock:
        _ft8_rx_clients.append(q)
        _ft8_clients_gone_at = 0.0

    async def _stream():
        try:
            yield b"data: {\"type\":\"connected\"}\n\n"
            # 再接続時: 進行中のQSOがあれば即送信してAndroid側のtxStateを復元
            if _qso.get("active"):
                import json as _json
                _state_map = {1: "pending", 3: "got_report", 5: "sending_73"}
                _qs = _state_map.get(_qso.get("state", 0), "pending")
                _qso_evt = _json.dumps({
                    "type": "qso_state", "state": _qs,
                    "dx_call": _qso.get("dx_call", ""),
                    "msg": _qso.get("next_msg", ""),
                    "tx_mode": _qso.get("tx_mode", ""),
                })
                yield f"data: {_qso_evt}\n\n".encode()
            loop = asyncio.get_running_loop()
            while True:
                try:
                    msg = await loop.run_in_executor(None, lambda: q.get(timeout=20.0))
                    yield msg
                except _queue.Empty:
                    yield b": keepalive\n\n"
        except (asyncio.CancelledError, GeneratorExit, BrokenPipeError, ConnectionResetError):
            pass
        except Exception as e:
            print(f"[ft8_rx_msgs] stream error: {e}")
        finally:
            global _ft8_clients_gone_at
            with _ft8_rx_clients_lock:
                try:
                    _ft8_rx_clients.remove(q)
                except ValueError:
                    pass
                if not _ft8_rx_clients:
                    # v4.12: 即停止せず猶予開始。送信中の1本は最後まで出し、AUTO/QSOは
                    # _FT8_CLIENT_GRACE_S の間 Pi 側で継続(期限切れはデコードループで停止)。
                    _ft8_clients_gone_at = time.time()
                    print(f"[ft8_rx_msgs] last client disconnected — grace {_FT8_CLIENT_GRACE_S:.0f}s "
                          f"(tx_active={_ft8_tx_active} auto={_auto_tx.get('active')} qso={_qso.get('active')})")

    return StreamingResponse(
        _stream(),
        media_type="text/event-stream",
        headers={"Cache-Control": "no-cache", "X-Accel-Buffering": "no"},
    )


# ─── FT8 ウォーターフォール用スペクトラム SSE ─────────────────────────────
_spectrum_clients:     list = []
_spectrum_clients_lock = threading.Lock()
_spectrum_running      = False
_spectrum_thread: threading.Thread | None = None

SPECTRUM_FFT   = 2048
SPECTRUM_BINS  = 256          # 出力ビン数 (0〜3 kHz を 256 分割)
SPECTRUM_HZ    = 4            # 毎秒更新回数
SPECTRUM_CHUNK = FT8_SAMPLE_RATE // SPECTRUM_HZ  # 3000 サンプル/フレーム


def _spectrum_broadcast(bins: list, extra: dict | None = None):
    payload: dict = {"bins": bins}
    if extra:
        payload.update(extra)
    msg = ("data: " + _json.dumps(payload) + "\n\n").encode()
    with _spectrum_clients_lock:
        for q in list(_spectrum_clients):
            if q.full():
                try: q.get_nowait()
                except _queue.Empty: pass
            try: q.put_nowait(msg)
            except _queue.Full: pass


def _spectrum_loop():
    global _spectrum_running
    try:
        import numpy as np
    except ImportError:
        print("[spectrum] numpy not available — pip install numpy")
        _spectrum_running = False
        return
    print("[spectrum] started")
    _mgr_sub.ensure("12000")
    sid, q = _mgr_sub.subscribe(maxsize=128)
    buf          = bytearray()
    need         = SPECTRUM_CHUNK * 2  # 16-bit PCM
    hann         = np.hanning(SPECTRUM_FFT).astype(np.float32)
    last_period  = -1
    try:
        while _spectrum_running:
            try:
                chunk = q.get(timeout=0.5)
            except _queue.Empty:
                continue
            buf.extend(chunk)
            while len(buf) >= need:
                frame, buf = buf[:need], buf[need:]
                pcm = np.frombuffer(bytes(frame), dtype=np.int16).astype(np.float32)
                pcm = np.pad(pcm, (0, max(0, SPECTRUM_FFT - len(pcm))))[:SPECTRUM_FFT]
                mag = np.abs(np.fft.rfft(pcm * hann))
                # 12 kHz / 2048 * 512 = 3000 Hz → bins 0..511
                mag = mag[:512]
                # 512 → 256 bins (max pool)
                mag = mag.reshape(SPECTRUM_BINS, 2).max(axis=1)
                # dB 変換・自動ノイズフロア正規化
                # 20%ile をノイズフロア(=黒)、その 30dB 上を赤にすることで
                # 絶対音量レベルに依存しない表示を実現する
                db    = 20.0 * np.log10(mag + 1.0)
                floor = float(np.percentile(db, 20))
                norm  = np.clip((db - floor) / 30.0 * 255.0, 0, 255).astype(np.uint8)
                # FT8/FT4ピリオド境界をスペクトラムフレームに埋め込む（横線同期用）
                # チャンク末尾ではなく開始時刻で判定（1チャンク=0.25秒分を補正）
                audio_t  = time.time() - SPECTRUM_CHUNK / FT8_SAMPLE_RATE
                utc_s    = int(audio_t) % 60
                if _ft8_is_ft4:
                    period_n = int(audio_t / 7.5) % 8
                else:
                    period_n = (utc_s // 15) % 4
                extra    = None
                if period_n != last_period:
                    last_period = period_n
                    extra = {"new_period": True, "period": period_n, "utc_sec": utc_s}
                _spectrum_broadcast(norm.tolist(), extra)
    finally:
        _mgr_sub.unsubscribe(sid)
        print("[spectrum] stopped")


@app.get("/ft8/spectrum")
async def ft8_spectrum(request: Request):
    """ウォーターフォール用 FFT スペクトラムを SSE ストリームで配信する。"""
    global _spectrum_thread, _spectrum_running
    qkey = request.query_params.get("api_key", "")
    hkey = request.headers.get("X-API-Key", "")
    if API_KEY and not (hmac.compare_digest(qkey or "", API_KEY) or hmac.compare_digest(hkey or "", API_KEY)):
        raise HTTPException(status_code=403, detail="Forbidden")

    q: _queue.Queue = _queue.Queue(maxsize=8)
    with _spectrum_clients_lock:
        _spectrum_clients.append(q)

    if not _spectrum_running or _spectrum_thread is None or not _spectrum_thread.is_alive():
        _spectrum_running = True
        _spectrum_thread = threading.Thread(target=_spectrum_loop, daemon=True, name="ft8_spectrum")
        _spectrum_thread.start()

    async def _stream():
        try:
            yield b"data: {\"type\":\"spectrum_start\"}\n\n"
            loop = asyncio.get_running_loop()
            while True:
                try:
                    msg = await loop.run_in_executor(None, lambda: q.get(timeout=2.0))
                    yield msg
                except _queue.Empty:
                    yield b": keepalive\n\n"
        except (asyncio.CancelledError, GeneratorExit, BrokenPipeError, ConnectionResetError):
            pass
        finally:
            with _spectrum_clients_lock:
                try: _spectrum_clients.remove(q)
                except ValueError: pass
            if not _spectrum_clients:
                _spectrum_running = False

    return StreamingResponse(
        _stream(),
        media_type="text/event-stream",
        headers={"Cache-Control": "no-cache", "X-Accel-Buffering": "no"},
    )


@app.get("/devices")
def list_devices():
    usb = glob.glob("/dev/ttyUSB*")
    acm = glob.glob("/dev/ttyACM*")
    serial = sorted([os.path.basename(d) for d in usb + acm])
    # USB の by-id 安定名も選択肢に加える。ttyUSBn は再起動や抜き挿しで番号が入れ替わるが、
    # by-id は不変。値 "serial/by-id/<name>" を cat にそのまま渡すと rigctld は
    # -r /dev/serial/by-id/<name> を使い、再起動後も同じ無線機を掴む(ポート取り違え防止)。
    serial_by_id = []
    try:
        _byid_dir = "/dev/serial/by-id"
        for _name in sorted(os.listdir(_byid_dir)):
            _tgt = ""
            try:
                _tgt = os.path.basename(os.path.realpath(os.path.join(_byid_dir, _name)))
            except Exception:
                pass
            _path = "serial/by-id/" + _name
            serial_by_id.append({"by_id": _name, "dev": _tgt, "path": _path})
            # serial にも by-id パスを含める。新UIは serial_by_id を使って「ttyUSBn + by-id併記」に
            # 結合表示し、結合済みの by-id 行は重複として除外する。旧UIや serial_by_id を扱えない
            # 状態でも、この serial 内の by-id が選択肢として表示される(by-id が消えない保険)。
            serial.append(_path)
    except Exception:
        pass
    audio = []
    try:
        result = subprocess.run(["arecord", "-L"], capture_output=True, text=True)
        lines = result.stdout.splitlines()
        current_id = None
        for line in lines:
            if not line.strip():
                continue
            if not line.startswith(" "):
                current_id = line.strip()
            else:
                if current_id:
                    audio.append({"id": current_id, "label": f"{line.strip()} ({current_id})"})
                    current_id = None
    except Exception as e:
        print(f"arecord error: {e}")
    return {"serial": serial, "serial_by_id": serial_by_id, "audio": audio}


@app.get("/rigs")
def list_rigs():
    rigs = []
    try:
        result = subprocess.run([_hamlib_bin("rigctl"), "-l"], capture_output=True, text=True, timeout=10)
        for line in result.stdout.splitlines():
            parts = line.strip().split()
            if len(parts) >= 3 and parts[0].isdigit():
                rigs.append({"id": int(parts[0]), "name": f"{parts[1]} {parts[2]}"})
    except FileNotFoundError:
        # Hamlib(rigctl)未導入/ビルド中。500にせず空リストを返す(アプリは「No rigs」で耐える)。
        print("[list_rigs] rigctl not found yet (Hamlib building?) — returning empty list", flush=True)
    except Exception as e:
        print(f"[list_rigs] {e}", flush=True)
    return {"rigs": rigs}


_open_radio_lock = threading.Lock()


@app.get("/radio/open")
def open_radio(model: int, cat: str, baud: int = 38400, audio: str = "", ptt: str = "", ptt_type: str = "RTS",
               mod_auto: int = -1):
    """v4.20: 同時に届いた /radio/open を1本ずつ処理する。
    iOSから2本同時に届き、両方が rigctld を起動して同じシリアルを2プロセスが開き合い、
    CATが全タイムアウト(「リグ切断」)になっていた(実機ログで確認)。2本目は1本目の完了を待ち、
    同じ設定なら「再利用」で返る。"""
    global current_mod_auto
    with _open_radio_lock:
        # v5.01: 変調入力の自動切替(1=使う 0=使わない)。送ってこない端末(M5・古いアプリ)では前の設定のまま
        if mod_auto in (0, 1):
            current_mod_auto = bool(mod_auto)
        return _open_radio_impl(model, cat, baud, audio, ptt, ptt_type)


def _open_radio_impl(model: int, cat: str, baud: int = 38400, audio: str = "", ptt: str = "", ptt_type: str = "RTS"):
    global current_model, current_cat, current_baud, current_ptt, current_ptt_type, poll_started, rig_cycle_idx, current_mode_list
    global _rig_open_started
    # パストラバーサル対策: /dev/ 配下の正当なデバイス名のみ許可する
    cat = _validate_dev_name(cat, "cat")
    ptt = _validate_dev_name(ptt, "ptt")
    _eff_ptt_type = _resolve_ptt_type(model, cat, ptt_type)
    # ★ 既に同一設定の rigctld が稼働・応答中なら、再起動しない(セッション再利用)。
    #   接続操作のたびに rigctld を再起動するとシリアルポートが再オープン(DTR/RTS トグル)され、
    #   FT-991 等の一部機種は接続直後に CAT が約30〜40秒完全無応答になる(「RigDisconnected」点滅)。
    #   同じリグに繋ぎ直すだけなら、動作中のセッションをそのまま使えば無応答は起きない。
    _same_cfg = (current_model == model and current_cat == cat and current_baud == baud
                 and current_ptt == ptt and current_ptt_type == _eff_ptt_type)
    _rig_alive = (rigctld_process is not None and rigctld_process.poll() is None and rigctl_alive())
    current_model = model
    current_cat = cat
    current_baud = baud
    current_ptt = ptt
    # Store effective PTT type (mirrors start_rigctld's Icom USB-to-RIG conversion)
    current_ptt_type = _eff_ptt_type
    # 再起動後も rigctld の自動復旧が効くように選択内容を残す
    _save_rig_selection()
    _mod_forget()   # v5.01: 接続のたびに変調入力を書き直す(CI-V直結で変えられている場合があるため)
    # ★ VFO切替サイクルの想定状態は接続のたびにリセット(前回の状態は無効になるため)
    rig_cycle_idx = 0
    # ★ モード一覧も機種が変わるたびにリセット(前回接続機種のリストが一瞬残らないように)
    # v5.00: 同じリグを使い続ける時は判定をやり直さないので消さない
    #   (2台目の端末や再接続の時に D-STAR・C4FM が一覧から消えていた)。
    if not (_same_cfg and _rig_alive):
        current_mode_list = None
    _rig_open_started = time.time()  # 再接続でも rig_ok の接続中猶予を起点化(FT-991の接続直後対策)
    if _same_cfg and _rig_alive:
        # 再利用: rigctld を再起動せず、ポーリングだけ確実に有効化する。
        # ★ VFO/モード判定(_detect_vfo_mode=\dump_caps)は再実行しない。同一リグでは既に判定済みで、
        #   再接続のたびに dump_caps を送ると FT-991 等が CAT を一時的に詰まらせ無応答になるため。
        print(f"[{_ts()}] [open_radio] same rig already running — reuse session (no rigctld restart, no re-probe)", flush=True)
        #   前回の判定が読めていなかった時だけ、もう一度判定する。
        if not _caps_probe_ok:
            threading.Thread(target=_detect_vfo_mode, daemon=True).start()
        if not poll_started:
            threading.Thread(target=poll_rig, daemon=True).start()
            threading.Thread(target=poll_signal, daemon=True).start()
            poll_started = True
        return {"status": "ok", "reused": True}
    _rig_open_started = time.time()  # rig_ok の接続中猶予の起点(start_rigctldより前に立てる)
    global rig_ab_side
    rig_ab_side = ""   # v4.21: 機種が変わったら非選択側表示をいったん消す
    global rig_is_ic7110
    # v5.00: 機種番号で決める(\dump_caps の応答が遅れると A/B 機とみなされ、Main/Sub 表示が消えていた)。
    rig_is_ic7110 = str(model) == str(_IC7110_LOCAL_MODEL)
    _ic7110_reset()
    global _sub_poll_fails
    _sub_poll_fails = 0
    radio_cache.update(sub_freq=0, sub_mode="", sub_label="")
    start_rigctld(model, cat, baud, ptt, ptt_type)
    # ★ 機種選択・接続のたびにVFO A/B か MAIN/SUB かを判定し直す
    threading.Thread(target=_detect_vfo_mode, daemon=True).start()
    if not poll_started:
        threading.Thread(target=poll_rig, daemon=True).start()
        threading.Thread(target=poll_signal, daemon=True).start()
        poll_started = True
    return {"status": "ok"}


@app.get("/radio/vfo_mode")
def get_vfo_mode():
    return {"mode": "mainsub" if _ms_civ() else rig_vfo_mode or "unknown"}


def _normalize_vfo_label(raw: str, mode: str) -> str:
    """Hamlibの生VFO文字列("VFOA"/"Main"等)を、M5に表示する短いラベルに正規化する。"""
    up = (raw or "").upper()
    if mode == "mainsub":
        return "Sub" if "SUB" in up else "Main"
    return "B" if ("VFOB" in up or up == "B") else "A"


# ★ MAIN/SUB機(2波同時受信機)向け3状態サイクル。
#   Main(シングル表示) -> M/S(デュアル表示,Main動作) -> S/M(デュアル表示,Sub動作)
#   -> Main(シングル表示) ...
#   実機で確認した制約:
#     ・シングル表示のままVFO切替(VSコマンド)を送っても実際には反映されない
#       (フリーズはしないが無視される)。デュアル表示中に送った時だけ確実に効く。
#     ・「シングル表示でSubのみ動作」という組み合わせ自体は無線機を直接操作すれば
#       可能だが、CAT経由では安定して到達できなかったため、このサイクルには含めない。
#   そのため全ての切替は必ずデュアル表示(FR00)経由で行い、Main側に戻る時だけ
#   最後にシングル表示(FR01)に戻す。
# 0:Main(single) 1:M/S(dual,Main動作) 2:S/M(dual,Sub動作)
_VFO_CYCLE_LABELS = ["Main", "M/S", "S/M"]
rig_cycle_idx = 0


@app.get("/radio/vfo_current")
def get_vfo_current():
    """接続直後などトグルしていない時点での、現在のVFO側をM5が知るためのエンドポイント。
    ★ rigctl_cmd()自体が内部でrig_lockを取得するため、ここで外側からも
      with rig_lock:すると同一スレッドでの二重ロックとなり永久デッドロックする
      (このバグでpoll_rig等の他のrig_lock使用箇所も巻き込んで全て停止していた)。"""
    mode = rig_vfo_mode or "ab"
    if _ms_civ():
        return {"mode": "mainsub", "side": radio_cache.get("vfo_side") or "Main", "dualwatch": radio_cache.get("dualwatch", -1)}
    if mode == "mainsub":
        _sync_cycle_idx_from_rig()   # v4.20: リグ本体の実際の操作側に合わせる
        return {"mode": mode, "side": _VFO_CYCLE_LABELS[rig_cycle_idx], "dualwatch": radio_cache.get("dualwatch", -1)}
    # ★ FT-991 は Hamlib の get_vfo('v')コマンドを送ると、接続直後に CAT が約30秒間完全に詰まり
    #   「RigDisconnected」が点滅する(実機で確認)。FT-991 では 'v' を送らず既定の A を返す
    #   (リグに一切触れない)。VFO側表示はトグル時に別途更新される。
    #   ※ FTX-1 等の Main/Sub 機は上の mode=="mainsub" 分岐で先に処理されるため、ここには来ない。
    global rig_ab_side
    if _is_ft991():
        if not rig_ab_side:
            rig_ab_side = "A"
        return {"mode": mode, "side": rig_ab_side, "raw": ""}
    cur = rigctl_cmd("v").strip()
    side = _normalize_vfo_label(cur, mode)
    if cur:
        rig_ab_side = side   # v4.21: 非選択側VFO表示用に覚えておく
    return {"mode": mode, "side": side, "raw": cur}


@app.post("/radio/vfo_toggle")
def toggle_vfo(two: int = 0):
    """two=1(v5.02 以降のアプリ): FTX-1 等でも Main ⇔ Sub の2つだけを切り替える(2波受信の ON/OFF は /radio/dualwatch)。
    two=0(M5・以前のアプリ): 従来どおり Main → M/S → S/M と巡回する"""
    global rig_cycle_idx, rig_ab_side, _last_sub_poll, _last_vfo_toggle
    _last_sub_poll = 0.0   # v4.21: 切替後に非選択側VFOを読み直す(主周波数が更新されてから: _poll_sub_vfo参照)
    _last_vfo_toggle = time.time()
    mode = rig_vfo_mode or "ab"

    # ★ ボタン連打対策: 前回のトグル要求がCAT送受信を含めて完全に終わる前に次の要求が
    #   来ると、rig_cycle_idxの読み取り→書き込みが複数リクエストにまたがって重なり、
    #   M5の表示と実機の状態がズレる不具合があった。非ブロッキングでロックを試み、
    #   既に処理中なら新しい要求はCATコマンドを一切送らずその場で拒否する
    #   (キューイングして後で処理すると、連打分が後からまとめて発火して余計に混乱するため)。
    if not vfo_toggle_lock.acquire(blocking=False):
        raise HTTPException(status_code=409, detail="VFO toggle already in progress")

    try:
        if _ms_civ():
            side = _ic7110_toggle()
            return {"mode": "mainsub", "side": side, "dualwatch": radio_cache.get("dualwatch", -1)}
        if mode != "mainsub":
            # A/B機種はシンプルな2状態トグル(フリーズ問題が確認されていないため現状維持)
            cur = rigctl_cmd("v").strip()
            cur_up = cur.upper()
            target = "VFOB" if ("VFOA" in cur_up or cur_up == "A") else "VFOA"
            raw = rigctl_cmd(f"V {target}")
            side = _normalize_vfo_label(target, mode)
            rig_ab_side = side   # v4.21: 非選択側VFO表示用
            radio_cache.update(sub_freq=0, sub_mode="", sub_label="")  # 次の読み取りまで古い値を出さない
            print(f"[vfo_toggle] {cur} -> {target} ('{raw.strip()}')", flush=True)
            return {"mode": mode, "from": cur, "to": target, "side": side}

        # ★ HamlibのVFO抽象化コマンド("V"/"v")はこの機種のバックエンドで正しく動作しない
        #   ことが実機で確認された(M5表示は切り替わるが無線機側は変わらない)。代わりに
        #   CATリファレンスで確認済みの生コマンド"VS"(VFO SELECT: 0=Main動作 1=Sub動作)を
        #   直接送る。EX/FA/FBと同様、応答が返らないコマンドのため_rig_send_no_replyを使う。
        #
        # ★ 実機で確認: VSコマンドはシングル表示のままだと(フリーズはしないが)実際には
        #   反映されない。デュアル表示中に送った時だけ確実に効く。そのため、どの遷移でも
        #   必ず一旦デュアル表示(FR00)にしてから切り替え、目標がシングル表示の状態(Main
        #   単独)ならその後シングル(FR01)に戻す、という手順で統一する。
        #
        # ★ next_idxの計算・CAT送信・rig_cycle_idxへの書き戻しを1回のrig_lockでまとめて
        #   保持する。分割していた頃はコマンド間のtime.sleep(0.3)の間にロックが解放され、
        #   poll_rig/poll_signalのバックグラウンドポーリング(f/m/t/l STRENGTH等、約1秒
        #   ごと)がその隙間に割り込んでCATを送ってしまい、無線機側のFR00→VS→FR01という
        #   状態遷移が想定通りに進まなかった。
        if two:
            _dw = _yaesu_dw_read()
            if _dw != 0:                     # 単独受信の時は切り替えられない(アプリが案内を出す)
                _f, _m, _sf, _sm = (radio_cache.get(k) for k in ("freq", "mode", "sub_freq", "sub_mode"))
                _rig_apply_cycle_idx_locked(1 if rig_cycle_idx == 2 else 2)
                # 読み直すまでの数秒、小さい表示が切り替え前のままにならないよう入れ替えておく
                radio_cache.update(sub_freq=_f or 0, sub_mode=_m or "", sub_label="Main" if rig_cycle_idx == 2 else "Sub")
                if _sf:
                    radio_cache["freq"] = _sf
                    if _sm:
                        radio_cache["mode"] = _sm
            _yaesu_show_side(_dw)
            label = _VFO_CYCLE_LABELS[rig_cycle_idx]
            print(f"[vfo_toggle] select -> {label} dw={_dw}", flush=True)
            return {"mode": mode, "side": label, "dualwatch": _dw}

        with rig_lock:
            next_idx = (rig_cycle_idx + 1) % 3
            target_main_active = next_idx in (0, 1)   # Main動作: 0=Main(single), 1=M/S(dual)
            target_single = next_idx == 0             # シングル表示に戻す: 0=Main のみ

            _rig_send_no_reply("w FR00;")
            time.sleep(0.3)
            _rig_send_no_reply(f"w VS{0 if target_main_active else 1};")
            if target_single:
                time.sleep(0.3)
                _rig_send_no_reply("w FR01;")

            rig_cycle_idx = next_idx

        if radio_cache.get("dualwatch", -1) >= 0:
            _yaesu_show_side(0 if rig_cycle_idx == 0 else 1)
        label = _VFO_CYCLE_LABELS[rig_cycle_idx]
        print(f"[vfo_toggle] cycle -> {label}", flush=True)
        return {"mode": mode, "side": label}
    finally:
        vfo_toggle_lock.release()


@app.post("/radio/vfo_swap")
def swap_vfo():
    """v4.50: IC-7110 の MAIN と SUB を入れ替える(送信は MAIN だけなので、SUB 側で送信したい時に使う)。"""
    global _last_sub_poll, _last_vfo_toggle
    if not _ms_civ():
        return {"ok": False, "error": "not supported"}
    if not vfo_toggle_lock.acquire(blocking=False):
        raise HTTPException(status_code=409, detail="VFO toggle already in progress")
    try:
        _last_sub_poll = 0.0
        _last_vfo_toggle = time.time()
        side = _ic7110_toggle(swap=True)
        return {"ok": True, "mode": "mainsub", "side": side, "dualwatch": radio_cache.get("dualwatch", -1)}
    finally:
        vfo_toggle_lock.release()


@app.post("/radio/dualwatch")
def set_dualwatch(on: int):
    """v5.02: デュアルワッチ(Yaesu は2波受信)。on=1 で ON、0 で OFF(SUB の音も表示も消える)。"""
    global _last_sub_poll
    if not _ms_civ() and rig_vfo_mode != "mainsub":
        return {"ok": False, "error": "not supported"}
    if not vfo_toggle_lock.acquire(blocking=False):
        raise HTTPException(status_code=409, detail="VFO toggle already in progress")
    try:
        ok = _ic7110_set_dw(bool(on)) if _ms_civ() else _yaesu_set_dw(bool(on))
        _last_sub_poll = 0.0
        return {"ok": ok, "mode": "mainsub", "side": radio_cache.get("vfo_side") or "Main", "dualwatch": radio_cache.get("dualwatch", -1)}
    finally:
        vfo_toggle_lock.release()


@app.post("/radio/civ_exchange")
def civ_exchange(hex: str = Form(...)):
    """v4.50: CI-V フレームを1つ送り、返事のフレームを返す。rigctld を止めずに send_raw で送るので CAT が切れず、
    ブリッジ用ポート(14652)も使わない。IC-7110 の D-STAR 設定・受信コール表示に使う。"""
    if not rig_is_ic7110:
        return {"ok": False, "error": "not supported"}
    try:
        b = bytes.fromhex((hex or "").strip())
    except ValueError:
        return {"ok": False, "error": "bad hex"}
    if len(b) < 6 or len(b) > 64 or b[:4] != b"\xfe\xfe\xba\xe0" or b[-1] != 0xFD or 0xFD in b[4:-1]:
        return {"ok": False, "error": "bad frame"}
    p = b[4:-1]
    # エコーバックONの時だけ使う返事の長さ(読み出しは中身の長さが決まっているものだけ)
    n = {b"\x1f\x00": 19, b"\x1f\x01": 31, b"\x03": 11, b"\x04": 8, b"\x15\x02": 9,
         b"\x20\x00\x02": 46, b"\x20\x01\x02": 40}.get(p, 6)   # 20 xx = D-STAR 受信コール・受信メッセージ(v5.01)
    with rig_lock:
        r = _ic7110_civ(p.hex(), n, tries=1)
    if r is None:
        return {"ok": False, "error": "no reply"}
    return {"ok": True, "reply": (b"\xfe\xfe\xe0\xba" + r + b"\xfd").hex().upper()}


@app.post("/radio/vfo_set")
def set_vfo_side(side: str = Form(...)):
    """v4.20: Main/Sub機の表示・操作側をアプリ(M5)の表示("Main"/"M/S"/"S/M")に合わせてリグへ反映する。
    M5接続直後に呼び、リグ本体の状態をアプリの表示どおりにそろえる(手順は vfo_toggle と同じ:
    一旦デュアル表示FR00 → VS で操作側 → Main単独ならFR01へ戻す)。A/B機種では何もしない。"""
    global rig_cycle_idx
    mode = rig_vfo_mode or "ab"
    if mode != "mainsub":
        return {"mode": mode, "side": side, "status": "ignored"}
    if side not in _VFO_CYCLE_LABELS:
        raise HTTPException(status_code=400, detail="side must be Main, M/S or S/M")
    if not vfo_toggle_lock.acquire(blocking=False):
        raise HTTPException(status_code=409, detail="VFO toggle already in progress")
    try:
        _rig_apply_cycle_idx_locked(_VFO_CYCLE_LABELS.index(side))
        if radio_cache.get("dualwatch", -1) >= 0:
            _yaesu_show_side(0 if side == "Main" else 1)
        print(f"[vfo_set] -> {side}", flush=True)
        return {"mode": mode, "side": side}
    finally:
        vfo_toggle_lock.release()


def _rig_apply_cycle_idx_locked(idx: int):
    """vfo_toggle_lock を持った状態で呼ぶ。リグを Main(単独)/M/S/S/M のidxにする。"""
    global rig_cycle_idx
    with rig_lock:
        _rig_send_no_reply("w FR00;")
        time.sleep(0.3)
        _rig_send_no_reply(f"w VS{0 if idx in (0, 1) else 1};")
        if idx == 0:
            time.sleep(0.3)
            _rig_send_no_reply("w FR01;")
        rig_cycle_idx = idx


@app.get("/radio/status")
def radio_status():
    # ★ rig_ok: リグ(rigctld経由)と通信できているか。M5側で切断警告(⚠)表示に使う。
    #   APRS送信中はpoll_rigが問い合わせを止めているため正常扱いにする。
    #   接続操作(/radio/open)直後は、リグから最初の正常応答が来るまで(最長20秒)正常扱いにする。
    now = time.time()
    # FT-991 は接続直後(~45秒)に CAT が断続的に詰まり自己復帰する既知のクセがあるため、その間は
    # 応答有無に関わらず「接続中」とみなし「RigDisconnected」を出さない(他機種は従来どおりの判定)。
    if _is_ft991() and (now - _rig_open_started < 45.0):
        connecting = True
    else:
        connecting = (last_rig_ok < _rig_open_started) and (now - _rig_open_started < _RIG_OPEN_GRACE_SEC)
    rig_ok = bool(tx_in_progress) or connecting or (now - last_rig_ok < 9.0)
    return {**radio_cache, "tx_main_only": _ms_civ() is not None, "tx_in_progress": tx_in_progress, "rig_ok": rig_ok, "api_version": API_VERSION, "ft8_decode_running": _ft8_decode_running}


@app.get("/radio/caps")
def radio_caps():
    # current_mode_listはopen_radio後にバックグラウンドでdump_capsから検出される、
    # 現在接続中の機種がHamlib上で実際にサポートするモード一覧(C4FM/DSTAR等の
    # 機種固有デジタルモードを含む)。未検出/未接続時は汎用の静的リストにフォールバック。
    modes = current_mode_list if current_mode_list else sorted(_FALLBACK_MODE_LIST)
    return {"modes": modes, "raw": ""}


@app.get("/radio/modes")
def list_modes():
    modes = current_mode_list if current_mode_list else _FALLBACK_MODE_LIST
    return {"modes": modes}


def _rig_set_freq(f: int):
    """周波数設定。v4.20: Main/Sub機(FTX-1等)はHamlibの"F"がアプリ表示中のVFOと別の側
    (Sub)を動かすことがあった(MEM SETのPOTAスポット選択で実機確認)。ポーリングと同じく
    rig_cycle_idxで動作VFOを決め、生CAT "FA"(Main)/"FB"(Sub) で直接設定する
    (SET形は無応答なので _rig_send_no_reply で送る)。それ以外の機種は従来どおり "F"。"""
    if rig_vfo_mode == "mainsub":
        vfo_cmd = "FB" if rig_cycle_idx == 2 else "FA"
        with rig_lock:
            _rig_send_no_reply(f"w {vfo_cmd}{int(f):09d};")
        return "RPRT 0"
    if _ic7110_on_sub():
        return _ic7110_sub_set_freq(f)
    return rigctl_cmd(f"F {f}")


# v4.20: Main/Sub機(FTX-1等)のモード設定。Hamlibの"M"も"F"と同じくSub側を変えてしまうため、
#   生CAT "MD<P1><P2>;"(P1: 0=Main 1=Sub)で表示中の側へ直接設定する。
#   P2 は Yaesu新CATのモードコード(FTX-1 CATリファレンス MD コマンド)。
_YAESU_MD_CODES = {
    "LSB": "1", "USB": "2", "CW": "3", "FM": "4", "AM": "5", "RTTY": "6", "CWR": "7",
    "PKTLSB": "8", "RTTYR": "9", "PKTFM": "A", "FMN": "B", "PKTUSB": "C", "AMN": "D",
    "PKTFMN": "F",
}


def _rig_set_mode(mode: str, width: int):
    """モード設定。Main/Sub機は対応表にあるモードを生CATで表示中の側へ送る(幅はリグがモード毎に
    記憶している値のまま)。表にないモード(C4FM/D-STAR等)とそれ以外の機種は従来どおり "M"。"""
    if rig_vfo_mode == "mainsub":
        code = _YAESU_MD_CODES.get(mode.upper())
        if code:
            side = "1" if rig_cycle_idx == 2 else "0"
            with rig_lock:
                _rig_send_no_reply(f"w MD{side}{code};")
            return "RPRT 0"
    if _ic7110_on_sub():
        return _ic7110_sub_set_mode(mode)
    return rigctl_cmd(f"M {mode} {width}")


def _setfreq_with_retry(f: int):
    for attempt in range(4):
        result = _rig_set_freq(f)
        if result is not None and "RPRT" in result:
            return
        time.sleep(1.0)

@app.post("/radio/setfreq")
def set_freq(f: int = Form(...)):
    global last_user_freq_change
    radio_cache["freq"] = f
    last_user_freq_change = time.time()
    threading.Thread(target=_setfreq_with_retry, args=(f,), daemon=True).start()
    return {"status": "ok", "freq": f}


SCOPE_MAX_POINTS = 256   # 1スイープの最大点数(刻みが細かすぎる/幅が広すぎる場合のクランプ)


@app.post("/radio/scope/sweep")
def scope_sweep(start: int = Form(...), stop: int = Form(...),
                step: int = Form(...), settle_ms: int = Form(40)):
    """バンドスコープ(簡易CATスイープ)。
    start〜stop を step 刻みでVFOを動かし、各点で 'l STRENGTH' を読み、
    [信号強度(dB)] の配列を返す。hamlib経由ではIQスペクトラムが取得できない
    ため、リグ自身を掃引して疑似スペクトラムを作る方式。

    - TX中は掃引しない(安全)。
    - 掃引中は poll_enabled=False + _scope_active=True で通常ポーリングを止め、
      rig_lock競合を避ける。
    - 掃引後は周波数とモードを元に戻す。バンドを跨ぐ掃引でリグが自動的にモードを
      変えても、掃引前のモードへ復元する(モードが勝手に変わらないように)。
    - 掃引中にユーザーがタップでQSY(/radio/setfreq)した場合は、そのQSY先を優先して
      復元する(スコープで選んだ周波数が掃引の復元で打ち消されないように)。
    """
    global poll_enabled, _scope_active, last_user_freq_change, last_user_mode_change

    if tx_in_progress or radio_cache.get("tx", False):
        return {"status": "busy", "reason": "tx"}
    if _ic7110_on_sub():
        return {"status": "busy", "reason": "sub"}   # 掃引は Hamlib 経由で MAIN 側を動かすため

    if step <= 0 or stop <= start:
        return {"status": "error", "reason": "bad_range"}

    # 既にスイープ中なら弾く(多重呼び出し対策)
    if not _scope_lock.acquire(blocking=False):
        return {"status": "busy", "reason": "scope"}

    saved_freq = int(radio_cache.get("freq") or start)
    saved_mode = radio_cache.get("mode") or ""
    saved_width = int(radio_cache.get("width") or 0)
    prev_poll = poll_enabled
    settle = max(0.0, min(settle_ms, 500)) / 1000.0

    # 点数をクランプ(刻みが細かすぎ/幅が広すぎる時は step を自動的に粗くする)
    n = (stop - start) // step + 1
    if n > SCOPE_MAX_POINTS:
        step = max(1, (stop - start) // (SCOPE_MAX_POINTS - 1))
        n = (stop - start) // step + 1

    freqs: list = []
    points: list = []
    try:
        poll_enabled = False
        _scope_active = True
        time.sleep(0.05)  # 進行中のポーリングが抜けるのを少し待つ

        f = start
        while f <= stop:
            rigctl_cmd(f"F {f}")
            if settle:
                time.sleep(settle)
            raw = rigctl_cmd("l STRENGTH")
            val = raw.split()[0] if raw else ""
            try:
                sig = float(val)
            except Exception:
                sig = -54.0  # 読めない時はS0相当のフロア
            freqs.append(f)
            points.append(sig)
            f += step
    finally:
        # 周波数とモードを復元してから通常ポーリングを再開。
        try:
            # 掃引中にユーザーがタップでQSYしていれば radio_cache["freq"] がその値に
            # なっている(掃引自体は radio_cache["freq"] を書き換えない)。その場合は
            # 掃引開始時の saved_freq ではなくユーザーのQSY先へ戻す。
            target = int(radio_cache.get("freq") or saved_freq)
            rigctl_cmd(f"F {target}")
            radio_cache["freq"] = target
            last_user_freq_change = time.time()
            # モードを掃引前へ復元(バンド跨ぎでの自動モード変更を打ち消す)。
            if saved_mode:
                w = 0 if saved_mode.upper() in ("FM", "PKTFM") else saved_width
                _rig_set_mode(saved_mode, w)
                radio_cache["mode"] = saved_mode
                radio_cache["width"] = saved_width
                last_user_mode_change = time.time()
        except Exception:
            pass
        _scope_active = False
        poll_enabled = prev_poll
        _scope_lock.release()

    return {"status": "ok", "start": start, "stop": stop, "step": step,
            "count": len(points), "freqs": freqs, "points": points}


_cw_tx_shift_hz: int = 0
_cw_tx_saved_rx_freq: int = 0


@app.post("/radio/set_tx_shift")
def set_tx_shift(shift_hz: int = Form(...)):
    """CW TX SHIFTエンドポイント: シフト値を記録するだけ(リグへの操作なし)。
    実際の周波数移動は /cw/send_morse の送信直前/直後に行う。
    これにより split/XIT 不要でCWキーイングが正常に動作する。"""
    global _cw_tx_shift_hz
    _cw_tx_shift_hz = shift_hz
    try:
        Path("/tmp/cw_tx_shift_hz").write_text(str(shift_hz))
    except Exception:
        pass
    return {"status": "ok", "shift_hz": shift_hz}


def _reassert_freq_after_mode(restore_freq: int):
    """モード変更でVFOがずれる機種(FT-991A等)対策。モード確定後、意図周波数へ留まるまで F を
    再送して読み戻し確認する。CW→SSB のようにリグが切替完了後に遅れてVFOを動かすケースも、
    読み戻しで一致するまで押さえ込むことで打ち消せる。
    ★ ターゲットは毎ループ radio_cache['freq'](=最新の意図周波数)を読む。モード変更直後に
      メモリーリコール等で別周波数が設定されたら即座にそちらへ追従し、古い周波数へ戻さない
      (前の操作から残っている再送ループがメモリー周波数を打ち消すのを防ぐ)。
    各ループで last_user_freq_change を更新し、本体ポーラーがずれた値をキャッシュしないようにする。"""
    global last_user_freq_change
    for _ in range(8):
        try:
            target = int(radio_cache.get("freq") or restore_freq)
        except (TypeError, ValueError):
            target = restore_freq
        if target <= 0:
            return
        last_user_freq_change = time.time()
        _rig_set_freq(target)
        time.sleep(0.2)
        last_user_freq_change = time.time()
        try:
            if rig_vfo_mode == "mainsub":
                with rig_lock:
                    got = _rig_get_vfo_freq("FB" if rig_cycle_idx == 2 else "FA")
                val = str(got) if got is not None else ""
            elif _ic7110_on_sub():
                with rig_lock:
                    val = str(_ic7110_read_selected()[0] or "")
            else:
                raw = rigctl_cmd("f")
                val = raw.split()[0] if raw else ""
            if val.lstrip("-").isdigit() and abs(int(val) - target) <= 10:
                last_user_freq_change = time.time()
                return
        except Exception:
            pass
    last_user_freq_change = time.time()

@app.post("/radio/civ_raw")
def civ_raw(hex: str = Form(...)):
    # 生CI-Vフレーム(Icom)を無線機へ送る。rigctldの send_cmd('w') はhamlibのCI-Vシリアルを壊す
    # (D-STARモードにできなくなる)ため使わず、rigctldを一時停止してポートを奪い、pyserialで直接
    # 送信→応答を読む→rigctldを再起動する(確実に反映&干渉なし)。D-STAR UR/R1/R2(1F 01)等に使用。
    # hex = "FEFEA4E01F01...FD"。数秒 CAT リンクが切れる(再接続される)。
    global rigctld_process, _rig_open_started
    # ★ rigctld停止〜再起動の間は /radio/status の rig_ok が false になり、アプリ/M5が
    #   D-STAR設定のたびに「リグ切断」を表示していた。/radio/open と同じ接続中猶予を適用する
    #   (再起動後にリグから最初の正常応答が得られるまで、最長 _RIG_OPEN_GRACE_SEC 秒は rig_ok=true)。
    _rig_open_started = time.time()
    try:
        h = (hex or "").strip().replace(" ", "").upper()
        if len(h) < 4 or len(h) % 2 != 0:
            return {"ok": False, "error": "bad hex"}
        if not _HAS_SERIAL:
            return {"ok": False, "error": "pyserial not available"}
        if not current_cat:
            return {"ok": False, "error": "no CAT device (open rig first)"}
        frame = bytes.fromhex(h)
        baud = int(current_baud or 38400)
        dev = current_cat if str(current_cat).startswith("/") else f"/dev/{current_cat}"
        reply_hex = ""
        with rig_lock:
            # 1. rigctld停止 → シリアルポート解放
            try:
                if rigctld_process and rigctld_process.poll() is None:
                    rigctld_process.terminate()
                    try:
                        rigctld_process.wait(timeout=3)
                    except Exception:
                        rigctld_process.kill(); rigctld_process.wait(timeout=2)
            except Exception:
                pass
            rigctld_process = None
            subprocess.run(["pkill", "-TERM", "-f", "rigctld"], capture_output=True)
            time.sleep(0.4)
            subprocess.run(["pkill", "-KILL", "-f", "rigctld"], capture_output=True)
            time.sleep(0.3)
            # 2. 直接シリアルで送信 → 応答を読む(エコー+FB/FA)
            #    hexに複数CI-Vフレーム(各 FE FE..FD)が連結されている場合は1つずつ分割して送る。
            #    一括バーストだとIC-705が後半フレーム(オフセット/DUP/1F 01)を取りこぼすため、
            #    各フレームごとに送信→短時間応答読み→次、とすることで確実に反映させる。
            try:
                with _serial.Serial(dev, baud, timeout=0.2) as ser:
                    # 連結バイト列を FE FE .. FD 単位に分割
                    frames = []
                    i = 0; n = len(frame)
                    while i < n:
                        if frame[i] == 0xFE and i + 1 < n and frame[i + 1] == 0xFE:
                            j = frame.find(0xFD, i)
                            if j == -1:
                                break
                            frames.append(frame[i:j + 1]); i = j + 1
                        else:
                            i += 1
                    if not frames:
                        frames = [frame]
                    buf = b""
                    ser.reset_input_buffer()
                    for fr in frames:
                        ser.write(fr); ser.flush()
                        dl = time.time() + 0.4
                        got = b""
                        while time.time() < dl:
                            chunk = ser.read(128)
                            if chunk:
                                got += chunk
                            elif got:
                                break
                        buf += got
                    reply_hex = buf.hex().upper()
            finally:
                # 3. rigctld 再起動(start_rigctldはrig_lockを取らないのでここで呼んでよい)
                start_rigctld(current_model, current_cat, current_baud, current_ptt, current_ptt_type)
        ok = "FB" in reply_hex   # Icom OK応答=FB、NG=FA
        return {"ok": ok, "reply": reply_hex}
    except Exception as e:
        try:
            start_rigctld(current_model, current_cat, current_baud, current_ptt, current_ptt_type)
        except Exception:
            pass
        return {"ok": False, "error": str(e)}

# ── 生CI-V TCPブリッジ(D-STAR遠隔用) ────────────────────────────────────────────
# rigctld(hamlib)では生CI-V(1F 01 / 20 00 02 等のD-STARコマンド)が扱えないため、D-STAR運用中だけ
# rigctldを止めてリグのUSBシリアルを生CI-VのTCPブリッジとして公開する。アプリ(CivBridgeService)が
# このポートへ直接CI-Vフレームを送受信し、ローカルCI-Vと全く同じD-STAR制御(DR/R1/R2/受信コール
# ポーリング)を遠隔で行える。D-STARを抜けたらブリッジを止めてrigctldを再起動する。
CIV_BRIDGE_PORT = 14652
civ_bridge_running = False
civ_bridge_thread = None

def _civ_bridge_loop(dev, baud):
    global civ_bridge_running, _rig_open_started
    srv = None; ser = None; conn = None
    try:
        srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        srv.bind(("0.0.0.0", CIV_BRIDGE_PORT)); srv.listen(1); srv.settimeout(1.0)
        ser = _serial.Serial(dev, baud, timeout=0.05)
        sfd = ser.fileno()
        idle_deadline = time.time() + 180   # 無クライアントが続いたら自動停止(保護)
        while civ_bridge_running:
            if conn is None:
                try: ser.reset_input_buffer()
                except Exception: pass
                try:
                    conn, _ = srv.accept(); idle_deadline = time.time() + 180
                except socket.timeout:
                    if time.time() > idle_deadline: break
                    continue
                except OSError:
                    continue
            try:
                rl, _, _ = select.select([conn, sfd], [], [], 1.0)
            except OSError:
                try: conn.close()
                except Exception: pass
                conn = None; idle_deadline = time.time() + 180; continue
            if conn in rl:
                try: data = conn.recv(512)
                except OSError: data = b""
                if not data:
                    try: conn.close()
                    except Exception: pass
                    conn = None; idle_deadline = time.time() + 180; continue
                try: ser.write(data)
                except Exception: pass
            if sfd in rl:
                try: r = ser.read(512)
                except Exception: r = b""
                if r:
                    try: conn.sendall(r)
                    except OSError:
                        try: conn.close()
                        except Exception: pass
                        conn = None; idle_deadline = time.time() + 180; continue
    except Exception:
        pass
    finally:
        for c in (conn, srv, ser):
            try:
                if c: c.close()
            except Exception: pass
        civ_bridge_running = False
        # ブリッジ終了→rigctld再起動中は rig_ok を接続中猶予で true 扱い(「リグ切断」誤表示防止)
        _rig_open_started = time.time()
        try:
            start_rigctld(current_model, current_cat, current_baud, current_ptt, current_ptt_type)
        except Exception:
            pass

@app.post("/radio/civ_bridge")
def civ_bridge(on: str = Form(...)):
    # on=1: rigctld停止→生CI-V TCPブリッジ開始(ポートCIV_BRIDGE_PORT)。on=0: ブリッジ停止→rigctld再起動。
    global civ_bridge_running, civ_bridge_thread, _rig_open_started
    try:
        enable = str(on).strip().lower() in ("1", "true", "on", "yes")
        # ブリッジ開始(rigctld停止)/停止(rigctld再起動)のどちらも数秒リグ応答が途切れる → 接続中猶予
        _rig_open_started = time.time()
        if enable:
            if civ_bridge_running:
                return {"ok": True, "port": CIV_BRIDGE_PORT, "note": "already running"}
            if not _HAS_SERIAL:
                return {"ok": False, "error": "pyserial not available"}
            if not current_cat:
                return {"ok": False, "error": "no CAT device (open rig first)"}
            dev = current_cat if str(current_cat).startswith("/") else f"/dev/{current_cat}"
            baud = int(current_baud or 38400)
            with rig_lock:
                try:
                    if rigctld_process and rigctld_process.poll() is None:
                        rigctld_process.terminate()
                        try: rigctld_process.wait(timeout=3)
                        except Exception: rigctld_process.kill(); rigctld_process.wait(timeout=2)
                except Exception: pass
                subprocess.run(["pkill", "-TERM", "-f", "rigctld"], capture_output=True); time.sleep(0.4)
                subprocess.run(["pkill", "-KILL", "-f", "rigctld"], capture_output=True); time.sleep(0.3)
            civ_bridge_running = True
            civ_bridge_thread = threading.Thread(target=_civ_bridge_loop, args=(dev, baud), daemon=True)
            civ_bridge_thread.start()
            return {"ok": True, "port": CIV_BRIDGE_PORT}
        else:
            civ_bridge_running = False
            t = civ_bridge_thread
            if t:
                t.join(timeout=4)   # スレッドのfinallyがrigctldを再起動する
            civ_bridge_thread = None
            return {"ok": True}
    except Exception as e:
        civ_bridge_running = False
        try:
            start_rigctld(current_model, current_cat, current_baud, current_ptt, current_ptt_type)
        except Exception: pass
        return {"ok": False, "error": str(e)}

@app.post("/radio/setmode")
def set_mode(mode: str = Form(...), width: int = Form(...), restore_freq: int = Form(0)):
    global last_user_mode_change, last_user_freq_change
    # ★ FTX-1等のYaesu(newcat)では、FMにSSB用の狭い幅(例: 2400)を付けて送ると
    #   Hamlibが「標準より狭い」と判断してFM-Nにしてしまう。FM系は幅固定(FM=16k/FM-N=9k)
    #   のため、幅0(=標準)で送って常にFM(ワイド)にする。FM-Nが欲しい場合はFMNを選ぶ。
    if mode.upper() in ("FM", "PKTFM"):
        width = 0
    # ★ D-STAR(DV)はフィルタ幅の概念が無く、幅を付けて送るとhamlibがDV切替を拒否して
    #   「モードが遷移しない」間欠失敗を起こす。C4FM/FMと同様に幅0(標準)で送る。
    if mode.upper() in ("DSTAR", "D-STAR", "DV"):
        width = 0
    _prev_mode = radio_cache.get("mode")
    _prev_width = radio_cache.get("width", 0)
    radio_cache["mode"] = mode
    radio_cache["width"] = width
    last_user_mode_change = time.time()
    # ★ restore_freq>0: モード変更でVFOがずれる機種(FT-991A等)対策。モードコマンド完了後に
    #   この周波数を再設定してずれを打ち消す。別スレッドの /radio/setfreq に任せると F が M より
    #   先に rig_lock を取って実行され、その後の M でVFOがずれてしまうため、ここで順序保証する。
    #   キャッシュとガードタイマーを先に張り、M 完了前のポーリングがずれた値を拾わないようにする。
    if restore_freq > 0:
        radio_cache["freq"] = restore_freq
        last_user_freq_change = time.time()
    def _set_and_check():
        global last_user_mode_change, last_user_freq_change
        result = None
        for _attempt in range(4):
            result = _rig_set_mode(mode, width)
            if not (result and result.startswith("RPRT") and result != "RPRT 0"):
                break
            if mode == "C4FM" and result == "RPRT -14":
                break
            time.sleep(1.0)
        # v4.50: IC-7110 の D-STAR は、Hamlib の M(26 00 17) の後に実際のモードを読み、DV でなければ
        #   06 17 を直接送る。結果は sub_note に残す(調査用)。
        if rig_is_ic7110 and mode.upper() in ("DSTAR", "D-STAR", "DV"):
            with rig_lock:
                m1 = _ic7110_civ("04", 8)
                fix = None
                if not (m1 and len(m1) >= 2 and m1[1] == 0x17):
                    fix = _ic7110_civ("0617", 6)
                    m1 = _ic7110_civ("04", 8)
            if m1 and len(m1) >= 2 and m1[1] == 0x17:
                result = "RPRT 0"
            elif m1:
                result = "RPRT -9"
            _ic7110_note(f"dstar[{_ic7110_sub['side']}]: result={result} mode={m1.hex() if m1 else 'no reply'} 0617={fix.hex() if fix else '-'}")
        mode_ok = True
        if result and result.startswith("RPRT") and result != "RPRT 0":
            # C4FM: FT-991A はモード切替中に CAT 応答が遅れ RPRT -14(BUSBUSY) を返すが、
            # リグは実際に C4FM へ切り替わっている(直後の 'm' タイムアウトで確認済み)。
            # BUSBUSY は成功として扱い、キャッシュを C4FM のまま維持する。
            if mode == "C4FM" and result == "RPRT -14":
                last_user_mode_change = time.time()
                print(f"[{_ts()}] [setmode] C4FM BUSBUSY treated as success", flush=True)
            else:
                radio_cache["mode"] = _prev_mode
                radio_cache["width"] = _prev_width
                mode_ok = False
                print(f"[{_ts()}] [setmode] '{mode}' failed ({result}), cache reverted to '{_prev_mode}'", flush=True)
        else:
            # M コマンド完了後にガードタイマーをリセット。
            # リクエスト受信時点(0.5s前)からではなく、コマンド完了後からポーリングを抑制することで、
            # リグの切替完了前に m クエリが古いモードを返してキャッシュを上書きするのを防ぐ。
            last_user_mode_change = time.time()
        # ★ モード確定後に周波数を戻す(順序保証)。モード切替直後はVFOが動くことがあるので
        #   少し落ち着かせてから設定する。モード変更が失敗したときはずれも起きないので戻さない。
        if mode_ok and restore_freq > 0 and mode.upper() != "C4FM":
            _reassert_freq_after_mode(restore_freq)
    threading.Thread(target=_set_and_check, daemon=True).start()
    return {"status": "ok", "mode": mode, "width": width}


def _ptt_off_watchdog():
    """FTX-1F等、出力ランプアップ中や送信時のRF回り込みでUSB/rigctldがリセット
    されることがあるリグ向け。"t"問い合わせでOFFを確認できるまで、一定間隔で
    T 0を送り続ける(最大20秒)。

    rigctld再起動(release_ptt=False、音声USBリセット復旧用)を挟んだ場合、
    再起動直後のrigctldは無線機の実際のTX状態を把握していない可能性があるため、
    "t"の単発の"0"応答を信用せず2回連続で"0"を確認するまで待つ。さらにその
    場合は、確認後・タイムアウト後のいずれでも念のため最後にもう一度無条件で
    T 0を送っておく(既にOFFなら無害、まだONなら最後の保険になる)。

    CW(内蔵キーヤー)・APRS(direwolf)はT 1/last_ptt_stateを経由せず独自にPTTを
    制御するため、それらが動き出したらこのwatchdogは無関係なT 0を送らないよう
    即座に打ち切る。"""
    PTT_OFF_RETRY_INTERVAL = 1.0
    PTT_OFF_WATCHDOG_SEC = 20.0
    deadline = time.time() + PTT_OFF_WATCHDOG_SEC
    _starting_proc = rigctld_process
    saw_restart = False
    consecutive_off = 0

    def _superseded():
        # ★ radio_cache["tx"]はpoll_rigが無線機への実際の"t"問い合わせ結果でも
        #   更新するため、「無線機がまだONのまま」という、このwatchdogがまさに
        #   直そうとしている状態そのものでTrueになりうる。それを"追い越された"
        #   と誤判定して即座に諦めてしまっていたため、ここではlast_ptt_state
        #   (ソフトウェアが明示的にONを命令したか)とtx_in_progress(APRS等の
        #   ソフトウェア駆動の送信中フラグ、poll_rigは触らない)のみを見る。
        return last_ptt_state == 1 or tx_in_progress or _morse_sending or _ft8_tx_active

    while time.time() < deadline:
        time.sleep(PTT_OFF_RETRY_INTERVAL)
        if _superseded():
            return  # 音声PTT ON / APRS TX / CW送信 / FT8送信に追い越された

        if rigctld_process is not _starting_proc:
            saw_restart = True  # rigctldプロセスが入れ替わった = 再起動が発生した

        if _rigctld_restarting:
            # 再起動処理の真っ最中はコマンドを送っても無駄。復旧を待つ。
            saw_restart = True
            consecutive_off = 0
            continue

        required_confirms = 2 if saw_restart else 1
        ptt_raw = rigctl_cmd_priority("t")
        if ptt_raw and ptt_raw.strip().split("\n")[0].strip() == "0":
            consecutive_off += 1
            if consecutive_off >= required_confirms:
                if saw_restart:
                    print(f"[{_ts()}] *** [PTT OFF watchdog] confirmed OFF after rigctld restart, sending final safety T 0", flush=True)
                    rigctl_cmd_priority("T 0")
                return  # OFF確認済み
            continue

        consecutive_off = 0
        if not ptt_raw:
            # "t"問い合わせ自体が無応答 = rigctldが落ちている(USBリセット等)。
            # 通常はaudio_tx側のUSBリセット検知(last_ptt_state==1が条件)が再起動を
            # キックするが、PTT ON→OFFが極端に速いとOFF処理でlast_ptt_stateが先に
            # 0になり、誰も再起動をキックしないまま放置されることがあった。
            # ここでwatchdog自身が再起動をキックして取りこぼしを防ぐ
            # (release_ptt=True: last_ptt_state==0なのでstart_rigctld自身のPTT解除
            #  ロジックにもT 0を送らせ、OFFを二重に確実にする)。
            print(f"[{_ts()}] *** [PTT OFF watchdog] rigctld unresponsive, triggering restart", flush=True)
            saw_restart = True
            if current_model and current_cat:
                _trigger_rigctld_restart(current_model, current_cat, current_baud,
                                          current_ptt, current_ptt_type, release_ptt=True)
            continue

        print(f"[{_ts()}] *** [PTT OFF watchdog] still ON, resending T 0", flush=True)
        rigctl_cmd_priority("T 0")

    if saw_restart:
        print(f"[{_ts()}] *** [PTT OFF watchdog] gave up after {PTT_OFF_WATCHDOG_SEC:.0f}s (rigctld restart occurred) — sending final safety T 0", flush=True)
        rigctl_cmd_priority("T 0")
    else:
        print(f"[{_ts()}] *** [PTT OFF watchdog] gave up after {PTT_OFF_WATCHDOG_SEC:.0f}s — radio may be stuck in TX!", flush=True)


@app.post("/radio/ptt")
def ptt(state: int = Form(...)):
    global last_ptt_state, last_heartbeat, _ft8_tx_active
    if state == 0:
        if last_ptt_state == 1:
            # サーバーが TX を命令していた場合のみ T 0 を送る。
            # last_ptt_state=0 の場合に T 0 を送ると C4FM モードで brief TX が発生する。
            # FTX-1F は ON 直後の出力ランプアップ中(~6秒)は T 0 を CI-V 的には正常応答
            # (RPRT 0)しつつ実際には無視することがあるため、単発リトライでは検知できない。
            # まず即座に1回送り、応答を待たせないようレスポンスは返す。実際に "t" 問い合わせで
            # OFFを確認できるまでは、バックグラウンドで一定間隔で送り続けるwatchdogに任せる。
            rigctl_cmd_priority("T 0")
            threading.Thread(target=_ptt_off_watchdog, daemon=True).start()
        else:
            print(f"[{_ts()}] [PTT OFF] T 0 skipped (last_ptt_state was already 0)", flush=True)
        radio_cache["tx"] = False
        last_ptt_state = 0
        _ft8_tx_active = False
        # direwolf の自動再起動はしない
        # audio RX が再接続すると /radio/audio が direwolf を停止して ffmpeg を起動するため
        # ここで direwolf を再起動すると ffmpeg と ALSA デバイスが競合してしまう
        # APRS 用の direwolf は /aprs_config・/aprs_stop が管理する
        return {"status": "ok", "ptt": 0}
    # ハートビート受信 — 即座に更新 (rigctlタイムアウトで遅延しないよう先頭で実施)
    last_heartbeat = time.time()
    if last_ptt_state == 1:
        # 既にTX中: rigctlを再送せず即リターン (watchdog対策)
        return {"status": "ok", "ptt": 1}
    # TX開始 (初回のみ): direwolfをSIGKILLで停止
    # ffmpegはaudio_tx開始時に停止する（audio RXストリームを早期に切断しない）
    subprocess.run(["pkill", "-9", "direwolf"], capture_output=True)
    result = rigctl_cmd_priority("T 1")
    if not result:
        # rigctld タイムアウト → 即座に再起動してクライアントにリトライを促す
        if current_model and current_cat and not _rigctld_restarting:
            print(f"[{_ts()}] [ptt] T 1 timeout — triggering rigctld restart", flush=True)
            _trigger_rigctld_restart(current_model, current_cat, current_baud,
                                      current_ptt, current_ptt_type)
        raise HTTPException(status_code=500, detail="rigctld timeout")
    radio_cache["tx"] = True
    last_ptt_state = 1
    return {"status": "ok", "ptt": 1}


@app.post("/radio/poll")
def set_poll(state: int = Form(...)):
    global poll_enabled
    poll_enabled = bool(state)
    return {"poll_enabled": poll_enabled}


@app.post("/radio/ptt_heartbeat")
def ptt_heartbeat():
    # WiFi PTTモード専用: last_heartbeatだけ更新、rigctlは呼ばない
    global last_heartbeat
    last_heartbeat = time.time()
    return {"status": "ok"}


@app.post("/radio/setlevel")
def set_level(name: str = Form(...), value: float = Form(...)):
    name = name.upper()
    # ★ v4.12: 旧M5(～3.20)はSPK長押しの音量を "VOL" で送っていたが、Hamlibに VOL
    #   というレベルは無く rigctld がエラーにしていた(リグ音量が変わらなかった原因)。
    #   リグの音量(AFゲイン)は Hamlib では "AF"。旧名も受け付けて AF として扱う。
    if name in ("VOL", "AFGAIN"):
        name = "AF"
    value = max(0.0, min(1.0, float(value)))
    radio_cache[name.lower()] = value
    if name == "AF":
        threading.Thread(target=_set_af_level, args=(value,), daemon=True).start()
    else:
        threading.Thread(target=lambda: rigctl_cmd(f"L {name} {value}"), daemon=True).start()
    return {"status": "ok", "level": name, "value": value}


def _set_af_level(value: float):
    """リグのAFゲイン(音量)を設定する。基本は Hamlib の "L AF"。
    Hamlib がその機種のAFレベルに未対応(RPRT負値)の場合、Yaesu新CAT機は生CAT "AG" で直接設定する。
    (FTX-1: AG P1=0(MAIN) P2..P4=000-255 / FT-991: AG0nnn; と同形式)"""
    r = rigctl_cmd(f"L AF {value:.3f}")
    if r and "RPRT 0" in r:
        return
    if _is_ftx1() or _is_ft991():
        n = int(round(value * 255))
        rigctl_cmd(f"W AG0{n:03d}; 0")
        print(f"[{_ts()}] [af] Hamlib L AF failed ({r!r}) -> raw AG0{n:03d};", flush=True)
    else:
        print(f"[{_ts()}] [af] L AF failed: {r!r}", flush=True)


@app.get("/radio/getlevel")
def get_level(name: str = Query("AF")):
    """レベルの現在値(0.0-1.0)をリグから読む。M5の音量調整モード開始時に使う。"""
    name = name.upper()
    if name in ("VOL", "AFGAIN"):
        name = "AF"
    val = None
    r = rigctl_cmd(f"l {name}")
    try:
        if r and not r.startswith("RPRT"):
            val = float(r.split()[0])
    except Exception:
        val = None
    if val is None and name == "AF" and (_is_ftx1() or _is_ft991()):
        raw = _rig_query_raw("AG0")
        m = re.search(r"AG0(\d{3})", raw or "")
        if m:
            val = int(m.group(1)) / 255.0
    if val is not None:
        radio_cache[name.lower()] = val
    return {"level": name, "value": val}


# FT-991 / FT-991A (Hamlib モデル 1035) は Hamlib の SBKIN/FBKIN 抽象化では
# BK-IN が正しく切り替わらない/読めないため、生の CAT コマンドで直接やり取りする。
# ★ FT-991 の BREAK-IN コマンドは公式CATリファレンス上 "BI" (BI0;=OFF / BI1;=ON)。
#   以前使っていた "BK" はFT-991には存在せず無視されていた(OFFにできなかった原因)。
_FT991_MODELS = {1035}
_FTX1_MODELS = {1051}


def _is_ft991() -> bool:
    return current_model in _FT991_MODELS


def _is_ftx1() -> bool:
    return current_model in _FTX1_MODELS


def _rig_query_raw(cmd: str) -> str:
    """Yaesu新CATの問い合わせ(応答あり)。"w CMD;" を送り ';' が来るまで読み溜めて返す。
    (FTX-1 等。_rig_get_vfo_freq と同じ受信方式の汎用版)"""
    s = None
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        s.settimeout(1.0)
        s.connect(("localhost", 4532))
        s.sendall(f"w {cmd};\n".encode())
        buf = b""
        deadline = time.time() + 1.0
        while time.time() < deadline:
            try:
                chunk = s.recv(4096)
            except socket.timeout:
                break
            if not chunk:
                break
            buf += chunk
            if b";" in buf:
                break
        return buf.decode(errors="replace").strip()
    except Exception:
        return ""
    finally:
        if s:
            try:
                s.close()
            except Exception:
                pass


def _yaesu_read_tuner():
    """Yaesu新CAT "AC;" でATU状態を読む。応答 "AC00n;" の n(0=OFF/1=ON/2=TUNE中)を返す。失敗時 None。"""
    raw = _rig_query_raw("AC")
    if raw:
        m = re.search(r'AC\d*(\d);', raw)
        if m:
            return int(m.group(1))
    return None


# ── v5.04: リグ本体のNR ──────────────────────────────────
#   FTX-1 : "RL<側><段階2桁>;" 00=OFF 01-10 (ON/OFF 専用の命令は無い。側 0=Main 1=Sub)
#   FT-991: "NR0<0|1>;" と "RL0<段階2桁>;" 01-15
#   ほか  : Hamlib の U/u NR と L/l NR (0.0-1.0)。段階は 0-15 で扱う
_nr_last_level = 5        # OFF から ON に戻す時の段階(FTX-1 は OFF にすると段階が消えるので覚えておく)
_nr_user_at = 0.0         # アプリから設定した時刻(直後の古い読み取りで表示を戻さない)
_nr_fails = 0
_nr_open_seen = -1.0


def _rig_nr_max() -> int:
    return 10 if _is_ftx1() else 15


def _rig_nr_side() -> str:
    return "1" if rig_vfo_mode == "mainsub" and rig_cycle_idx == 2 else "0"


def _rig_nr_read():
    """リグの NR を読む。(ON/OFF, 段階)、読めなければ None"""
    global _nr_last_level
    if _is_ftx1():
        m = re.search(r"RL[01](\d\d);", _rig_query_raw("RL" + _rig_nr_side()) or "")
        if not m:
            return None
        lv = int(m.group(1))
        if lv > 0:
            _nr_last_level = lv
        return (1 if lv > 0 else 0, lv if lv > 0 else _nr_last_level)
    if _is_ft991():
        m = re.search(r"NR0([01]);", _rig_query_raw("NR0") or "")
        n = re.search(r"RL0(\d\d);", _rig_query_raw("RL0") or "")
        if not m or not n:
            return None
        return (int(m.group(1)), int(n.group(1)))
    def num(cmd):
        v = (rigctl_cmd(cmd) or "").split()
        return float(v[0]) if v and re.fullmatch(r"\d+(\.\d+)?", v[0]) else None
    on = num("u NR")
    if on is None:
        return None
    lv = num("l NR")
    return (1 if on else 0, int(round(min(1.0, lv or 0.0) * 15)))


def _rig_nr_write(on, level) -> bool:
    """リグの NR を設定する。on / level は None なら変えない"""
    global _nr_last_level
    if level is not None:
        level = max(0, min(_rig_nr_max(), int(level)))
    if _is_ftx1():
        if level is not None and level > 0:
            _nr_last_level = level
        cur = radio_cache["nr_on"] == 1 if on is None else bool(on)
        if on is None and not cur:
            return True                   # OFF のまま段階だけ変えた: ON にした時に使う
        lv = min(10, max(1, _nr_last_level)) if cur else 0
        with rig_lock:
            _rig_send_no_reply(f"w RL{_rig_nr_side()}{lv:02d};")
        return True
    if _is_ft991():
        with rig_lock:
            if level is not None:
                _rig_send_no_reply(f"w RL0{max(1, level):02d};")
            if on is not None:
                _rig_send_no_reply(f"w NR0{1 if on else 0};")
        return True
    ok = True
    if level is not None:
        ok = "RPRT 0" in (rigctl_cmd(f"L NR {level / 15:.4f}") or "") and ok
    if on is not None:
        ok = "RPRT 0" in (rigctl_cmd(f"U NR {1 if on else 0}") or "") and ok
    return ok


def _rig_nr_refresh() -> bool:
    r = _rig_nr_read()
    if r is None:
        return False
    radio_cache["nr_on"], radio_cache["nr_level"], radio_cache["nr_max"] = r[0], r[1], _rig_nr_max()
    return True


def _rig_nr_poll() -> float:
    """poll_rig から呼ぶ。次に読むまでの秒数を返す"""
    global _nr_fails, _nr_open_seen
    if _nr_open_seen != _rig_open_started:          # 接続し直した: 前の機種の値を消す
        _nr_open_seen = _rig_open_started
        _nr_fails = 0
        radio_cache["nr_on"], radio_cache["nr_level"], radio_cache["nr_max"] = -1, 0, 0
    if _is_ft991() and time.time() - _rig_open_started < 60.0:
        return 5.0                                  # FT-991 は接続直後に CAT が詰まりやすい
    if time.time() - _nr_user_at < 2.0:
        return 2.0
    if _rig_nr_refresh():
        _nr_fails = 0
        return 6.0
    _nr_fails += 1
    if _nr_fails >= 3:                              # 非対応の機種を問い合わせ続けない
        radio_cache["nr_on"], radio_cache["nr_max"] = -1, 0
        return 60.0
    return 6.0


@app.get("/radio/rig_nr")
def get_rig_nr():
    ok = _rig_nr_refresh()
    return {"ok": ok, "nr_on": radio_cache["nr_on"], "nr_level": radio_cache["nr_level"], "nr_max": radio_cache["nr_max"]}


@app.post("/radio/rig_nr")
def set_rig_nr(on: int = Form(-1), level: int = Form(-1)):
    """v5.04: リグ本体の NR。on: 1=ON 0=OFF -1=変えない、level: 段階(-1=変えない)"""
    global _nr_user_at
    _nr_user_at = time.time()
    ok = _rig_nr_write(None if on < 0 else on, None if level < 0 else level)
    if ok:
        if on >= 0:
            radio_cache["nr_on"] = 1 if on else 0
        if level >= 0:
            radio_cache["nr_level"] = min(level, _rig_nr_max())
        radio_cache["nr_max"] = _rig_nr_max()
    _nr_user_at = time.time()
    return {"ok": ok, "nr_on": radio_cache["nr_on"], "nr_level": radio_cache["nr_level"], "nr_max": radio_cache["nr_max"]}


def _ft991_read_bkin():
    """FT-991 の BREAK-IN 状態を生CAT("BI;")で問い合わせる。1/0、取得失敗時は None。"""
    raw = rigctl_cmd("w BI;")
    if raw:
        m = re.search(r'BI([01])', raw)
        if m:
            return int(m.group(1))
    return None


@app.post("/radio/setbkin")
def set_bk_in(state: int = Form(...)):
    try:
        # FT-991/FT-991A は Hamlib の SBKIN を使わず、生CAT "BI0;"/"BI1;" で直接設定する
        # (Hamlib 抽象化では BK-IN が正しく切り替わらないため)
        if _is_ft991():
            # SETは無応答のため、rig_lockを2秒握り続けないよう _rig_send_no_reply で送る
            with rig_lock:
                raw = _rig_send_no_reply("w BI" + ("1" if state else "0") + ";")
            radio_cache["bk_in"] = state
            return {"ok": True, "bk_in": state, "raw": str(raw), "mode": "ft991_cat"}
        # 1. Hamlib standard (works on some rigs)
        #    v4.50: フルブレークインを選んでいる時は、ONに戻してもフルのままにする
        raw1 = rigctl_cmd("U FBKIN 1" if state and _bkin_full else "U SBKIN " + str(state))
        if raw1 is not None and "RPRT 0" in raw1:
            radio_cache["bk_in"] = state
            return {"ok": True, "bk_in": state, "raw": raw1}
        # 2. FT-991A raw CAT: BK1; = semi break-in ON, BK0; = OFF
        # B=\x42  K=\x4b  1=\x31 / 0=\x30  ;=\x3b
        val_hex = "31" if state else "30"
        raw2 = rigctl_cmd("w \\x42\\x4b\\x" + val_hex + "\\x3b")
        ok = raw2 is not None
        if ok:
            radio_cache["bk_in"] = state
        return {"ok": ok, "bk_in": state, "raw1": str(raw1), "raw2": str(raw2)}
    except Exception as e:
        return {"ok": False, "error": str(e)}


_bkin_full = False   # v4.50: フルブレークインを選んでいるか


def _bkin_read():
    """(モード, ディレイ) を読む。モード 0=OFF 1=セミ 2=フル、ディレイは短点数×10(20〜130)。読めなければ None。"""
    global _bkin_full
    def num(cmd):
        v = (rigctl_cmd(cmd) or "").split()
        return int(float(v[0])) if v and re.fullmatch(r"\d+(\.\d+)?", v[0]) else None
    mode, raw = num("u SBKIN"), num("l BKINDL")
    delay = None if raw is None else round(20 + raw * 110 / 255)    # CI-V 14 0F: 0=2.0短点 〜 255=13.0短点
    if mode in (1, 2):
        _bkin_full = mode == 2
    return mode, delay


@app.get("/radio/bkin_delay")
def get_bkin_delay():
    """v4.50: CW の送信→受信の復帰の設定(Icom のみ)。"""
    if not (str(current_model or "").isdigit() and 3000 <= int(current_model) <= 3999):
        return {"ok": False, "error": "not supported"}
    mode, delay = _bkin_read()
    if mode is None or delay is None:
        return {"ok": False, "error": "unreadable"}
    return {"ok": True, "mode": mode, "delay": delay}


@app.post("/radio/bkin_delay")
def set_bkin_delay(mode: int = Form(...), delay: int = Form(0)):
    """mode 1=セミ(delay=短点数×10, 20〜130) / 2=フル。設定後に読み直した値を返す。"""
    global _bkin_full
    if not (str(current_model or "").isdigit() and 3000 <= int(current_model) <= 3999):
        return {"ok": False, "error": "not supported"}
    if mode not in (1, 2) or (mode == 1 and not 20 <= delay <= 130):
        return {"ok": False, "error": "bad value"}
    if mode == 1:
        rigctl_cmd(f"L BKINDL {round((delay - 20) * 255 / 110)}")
        rigctl_cmd("U SBKIN 1")
    else:
        rigctl_cmd("U FBKIN 1")
    m, d = _bkin_read()
    if m is not None:
        _bkin_full = m == 2
        radio_cache["bk_in"] = m
    # リグは内部で丸めるので、ディレイは±2(0.2短点)まで同じとみなす
    ok = m == mode and (mode == 2 or (d is not None and abs(d - delay) <= 2))
    return {"ok": ok, "mode": m, "delay": d}


@app.get("/radio/getbkin")
def get_bk_in():
    # FT-991/FT-991A は生CATで BK 状態を問い合わせる
    if _is_ft991():
        v = _ft991_read_bkin()
        if v is not None:
            radio_cache["bk_in"] = v
        return {"bk_in": radio_cache.get("bk_in", 0)}
    # Try SBKIN first (semi break-in), fall back to FBKIN (full break-in)
    val = 0
    for func in ("SBKIN", "FBKIN"):
        raw = rigctl_cmd(f"u {func}")
        try:
            v = raw.split()[0] if raw else ""
            if v.lstrip("-").isdigit():
                val = int(v)
                break
        except Exception:
            pass
    radio_cache["bk_in"] = val
    return {"bk_in": val}


# アンテナチューナー(ATU) 制御。state: 0=OFF / 1=ON / 2=TUNE開始。
# Hamlib の RIG_FUNC_TUNER を第一候補にし、効かない機種(Yaesu新CAT: FT-991/FTX-1等)は
# 生CAT "AC00n;"(0=OFF/1=ON/2=TUNE開始)にフォールバックする(BK-INの BI コマンドと同方式)。
# ATU非対応機・未接続では ok=False を返す(アプリが「チューナーを使えません」と表示する)。
def _yaesu_tuner_took() -> bool:
    """v5.02: AC で ON/TUNE を送った後、本当に ON(1)/TUNE中(2) になったかを読み直す。
    OFF のまま・"?;"(機能なし)・応答なし(リグ未接続)なら False。チューン中は応答が遅れることがあるので3回まで読む"""
    time.sleep(0.6)
    for _ in range(3):
        v = _yaesu_read_tuner()
        if v is not None:
            return v != 0
        time.sleep(0.4)
    return False


@app.post("/radio/settuner")
def set_tuner(state: int = Form(...)):
    try:
        digit = "2" if state == 2 else ("1" if state else "0")
        # FTX-1(Yaesu新CAT): SETは無応答のため _rig_send_no_reply で生CATを直接送る。
        # ★ 実機確認: FTX-1 の AC は P1=1 固定。"w AC;" の応答が "AC100;"(OFF) で、
        #   P1=0 の "AC00n;" は "?;" で拒否された。末尾桁(P3)が 0=OFF/1=ON/2=TUNE開始。
        #   よって書式は "AC10n;"(FT-991 の "AC00n;" とは P1 が異なる)。
        if _is_ftx1():
            _rig_send_no_reply("w AC10" + digit + ";")
            if state and not _yaesu_tuner_took():
                radio_cache["tuner"] = 0
                return {"ok": False, "tuner": 0, "reason": "not_available", "mode": "ftx1_ac"}
            radio_cache["tuner"] = 1 if state else 0
            return {"ok": True, "tuner": radio_cache.get("tuner", 0), "mode": "ftx1_ac"}
        # 1. Hamlib 標準 set_func TUNER (TUNE開始=2 も 1 として扱う)
        raw1 = rigctl_cmd("U TUNER " + ("1" if state else "0"))
        if raw1 is not None and "RPRT 0" in raw1:
            radio_cache["tuner"] = 0 if state == 0 else 1
            if state:
                # チューナーをつないでいないリグは、受け付けても ON にならないことがある。本当に ON か読み直す
                time.sleep(0.6)
                chk = (rigctl_cmd("u TUNER") or "").split()
                if chk and chk[0] == "0":
                    radio_cache["tuner"] = 0
                    return {"ok": False, "tuner": 0, "reason": "not_available", "raw": raw1}
            return {"ok": True, "tuner": radio_cache["tuner"], "raw": raw1}
        if not (1000 <= int(current_model or 0) < 2000):
            # Yaesu 以外が断った = チューナーなし(未接続)。下の Yaesu 用の命令は送らず、ON 表示にもしない
            radio_cache["tuner"] = 0
            return {"ok": False, "tuner": 0, "reason": "not_available", "raw": str(raw1)}
        # 2. Yaesu new-CAT raw fallback: AC00{0|1|2};
        # SETは無応答のため、rig_lockを2秒握り続けないよう _rig_send_no_reply で送る
        with rig_lock:
            raw2 = _rig_send_no_reply("w AC00" + digit + ";")
        ok = raw2 is not None
        if ok and state and not _yaesu_tuner_took():
            ok = False
        radio_cache["tuner"] = 1 if (ok and state) else 0
        return {"ok": ok, "tuner": radio_cache.get("tuner", 0), "raw1": str(raw1), "raw2": str(raw2)}
    except Exception as e:
        return {"ok": False, "error": str(e)}


@app.get("/radio/gettuner")
def get_tuner():
    # FTX-1 は "AC;" で読む。それ以外は Hamlib get_func TUNER。読めない機種はキャッシュ値を返す。
    if _is_ftx1():
        v = _yaesu_read_tuner()
        if v is not None:
            radio_cache["tuner"] = 0 if v == 0 else 1
        return {"tuner": radio_cache.get("tuner", 0)}
    raw = rigctl_cmd("u TUNER")
    try:
        v = raw.split()[0] if raw else ""
        if v.lstrip("-").isdigit():
            radio_cache["tuner"] = 1 if int(v) else 0
    except Exception:
        pass
    return {"tuner": radio_cache.get("tuner", 0)}


@app.post("/radio/setpower")
def set_power(value: float = Form(...)):
    radio_cache["power"] = value
    threading.Thread(target=lambda: rigctl_cmd(f"L RFPOWER {value}"), daemon=True).start()
    return {"status": "ok", "power": value}


@app.get("/radio/audio")
def audio_stream(request: Request, background_tasks: BackgroundTasks):
    from fastapi.responses import Response
    rate = request.query_params.get("rate", "8000")
    if not rate.isdigit():
        rate = "8000"
    if _sstv_tx_now():       # SSTV 送信中は録音を始めない(アプリは少し待ってつなぎ直す)
        return Response(status_code=503, content="SSTV TX in progress")
    t0 = time.time()
    print(f"[audio_rx] connect rate={rate}")

    # Only tear the FT8 capture down when this capture actually has to be (re)started.
    #
    # This block used to run on every connect, including the very common case where ffmpeg is
    # already streaming at the requested rate. Killing arecord and sleeping 150 ms each time
    # disturbed a perfectly healthy capture, and a client that reconnects mid-message then
    # waited out the restart plus the first-data timeout below. Seconds of audio went missing,
    # which at 45.45 baud is several characters. Losing a shift character that way corrupts
    # every letter after it, seen on the air as JI1ORE arriving as JI143.
    _already = (_mgr_rx.proc is not None and _mgr_rx.proc.poll() is None
                and getattr(_mgr_rx, "_rate", None) == rate)
    if not _already:
        _mgr_sub.stop()  # FT8用arecord|soxを停止してALSAを解放
        # shellのSIGTERM後もarecordが残留することがあるため強制kill
        subprocess.run(["pkill", "-9", "arecord"], capture_output=True)
        time.sleep(0.15)  # ALSAデバイス解放を確実に待機
    proc = _mgr_rx.ensure(rate)

    # ffmpeg即死 = aplayとのALSA競合 or デバイス未解放の場合、待ってから再起動
    if proc.poll() is not None:
        print(f"[audio_rx] ffmpeg dead, waiting for aplay/arecord release...")
        deadline = time.time() + 0.8
        while time.time() < deadline:
            busy = (subprocess.run(["pgrep", "-x", "aplay"],   capture_output=True).returncode == 0 or
                    subprocess.run(["pgrep", "-x", "arecord"], capture_output=True).returncode == 0)
            if not busy:
                break
            time.sleep(0.05)
        proc = _mgr_rx._start(rate)
        time.sleep(0.1)
        if proc.poll() is not None:
            time.sleep(0.05)  # stderr スレッドが最後の行を拾うのを待つ
            err = _mgr_rx.stderr_tail()
            print(f"[audio_rx] ffmpeg dead after aplay-wait: {err}")
            return Response(status_code=503, content=f"ffmpeg error: {err}")

    sid, q = _mgr_rx.subscribe(maxsize=32)

    # ffmpegが実際にデータを出力しているか確認（PipeWire等の遅延死を検出）
    # ★ Pi では ffmpeg のコールドスタート(バイナリ読込+ALSA open+probe)に 1〜2 秒かかる
    #   ことがあり、旧 0.6 秒だと起動直後の接続が毎回タイムアウトしていた。
    first_data = None
    deadline = time.time() + 2.5
    while time.time() < deadline:
        try:
            first_data = q.get(timeout=0.05)
            break
        except _queue.Empty:
            if proc.poll() is not None:
                break

    if first_data is None:
        _mgr_rx.unsubscribe(sid)
        alive = proc.poll() is None
        time.sleep(0.05)
        err = _mgr_rx.stderr_tail()
        state = "alive, silent" if alive else f"exited rc={proc.returncode}"
        print(f"[audio_rx] no data from ffmpeg ({time.time()-t0:.3f}s, {state}): {err}")
        # ★ 生きているのに音声を出さない ffmpeg は使い回しても永久に沈黙したまま
        #   (クライアントが 0.5 秒ごとに再接続するため idle 停止も走らない)。
        #   ここで必ず止めて、次の接続で新しいプロセスから始める。
        _mgr_rx.stop()
        return Response(status_code=503, content=f"ffmpeg no data ({state}): {err}")

    print(f"[audio_rx] ready {time.time()-t0:.3f}s")

    def stream():
        try:
            yield first_data
            while True:
                try:
                    data = q.get(timeout=0.2)
                    yield data
                except _queue.Empty:
                    if _mgr_rx.proc is not proc or proc.poll() is not None:
                        break
        except (GeneratorExit, BrokenPipeError, ConnectionResetError):
            pass

    def cleanup():
        _mgr_rx.unsubscribe(sid)
        print("[audio_rx] client disconnected")

    return StreamingResponse(stream(), media_type="application/octet-stream",
                             background=BackgroundTask(cleanup))


@app.get("/admin/amixer")
def admin_amixer():
    """Read-only dump of the sound card's mixer controls.

    Needed because a dead-flat capture level is the signature of hardware AGC on the USB
    codec, and AGC in front of a modem continuously rewrites the amplitude relationship the
    mark/space detector depends on. Measured on the IC-705's Pi: 49 s of capture sat at
    -22.3 dBFS with a peak near 8000 and never moved, transmission or not.
    """
    out = {}
    for label, dev in (("capture", _alsa_capture_dev), ("playback", _alsa_playback_dev)):
        card = _alsa_card_name(dev)
        if not card:
            out[label] = {"card": "", "error": "no CARD= in device name"}
            continue
        try:
            r = subprocess.run(["amixer", "-c", card, "contents"],
                               capture_output=True, text=True, timeout=5)
            out[label] = {"card": card, "rc": r.returncode,
                          "contents": r.stdout or r.stderr}
        except Exception as e:
            out[label] = {"card": card, "error": repr(e)}
    try:
        r = subprocess.run(["arecord", "-l"], capture_output=True, text=True, timeout=5)
        out["arecord_l"] = r.stdout or r.stderr
    except Exception as e:
        out["arecord_l"] = repr(e)
    return out


@app.get("/radio/audio_device")
def get_audio_device():
    return {"capture": _alsa_capture_dev, "playback": _alsa_playback_dev}

@app.post("/radio/audio_device")
async def set_audio_device(request: Request):
    global _alsa_capture_dev, _alsa_playback_dev
    try:
        data = await request.json()
    except Exception:
        raise HTTPException(status_code=400, detail="Invalid JSON")
    capture = data.get("capture", "").strip()
    playback = data.get("playback", "").strip()
    if capture:
        _alsa_capture_dev = capture
    if playback:
        _alsa_playback_dev = playback
    # ffmpegは次回接続時に _ensure_ffmpeg() がデバイス変更を検知して自動再起動する
    # :50000 の音声プロセスにも伝えるためファイルへ保存する(別プロセスなので変数は共有されない)
    _save_alsa_devices()
    print(f"[audio_device] capture={_alsa_capture_dev} playback={_alsa_playback_dev}")
    return {"capture": _alsa_capture_dev, "playback": _alsa_playback_dev}

@app.post("/radio/audio_device_ft8")
async def set_audio_device_ft8(request: Request):
    try:
        data = await request.json()
    except Exception:
        raise HTTPException(status_code=400, detail="Invalid JSON")
    capture = data.get("capture", "").strip()
    _mgr_sub.capture_dev_override = capture
    _mgr_sub.stop()  # 次回接続時に新デバイスで再起動
    print(f"[audio_device_ft8] capture_override={capture!r}")
    return {"capture_ft8": capture}


@app.get("/radio/noise_reduction")
def get_noise_reduction():
    return {"level": _noise_reduction_level}

@app.post("/radio/noise_reduction")
def set_noise_reduction(level: int = Form(...)):
    """v5.04: Pi 側の NR は廃止(古いアプリから呼ばれても何もしない)。リグの NR は /radio/rig_nr"""
    return {"level": 0}


@app.post("/radio/cw_decode")
def set_cw_decode(active: int = Form(...)):
    global _cw_decode_active
    _cw_decode_active = bool(active)
    # CWデコードのON/OFFでフィルター経路(afftdn無し/狭帯域)が変わるので常に再適用する
    _mgr_rx._af = _build_rx_af(_noise_reduction_level)
    _mgr_rx.stop()  # AudioStreamServiceの自動再接続で新フィルターを適用
    return {"cw_decode": _cw_decode_active}


@app.post("/radio/cw_nr")
def set_cw_nr(active: int = Form(...), center: int = Form(0)):
    """CWデコード中のNR(CWピッチ中心の狭帯域BPF) ON/OFF。centerは復号中トーンのHz(0=既定650)。
    afftdnを使わないので単コアPiでも音切れしない。(v3.34)"""
    global _cw_nr_narrow, _cw_nr_center
    _cw_nr_narrow = bool(active)
    _cw_nr_center = int(center)
    if _cw_decode_active:
        _mgr_rx._af = _build_rx_af(_noise_reduction_level)
        _mgr_rx.stop()
    return {"cw_nr": _cw_nr_narrow, "center": _cw_nr_center}


@app.post("/radio/audio_tx")
async def audio_tx(request: Request, rate: int = 8000, ptt: int = 0):
    global last_heartbeat, last_ptt_state, _ft8_tx_active
    if (_ft8_tx_active or _rtty_tx_active) and ptt == 0:
        print(f"[audio_tx] rejected (TX active): rate={rate}")
        raise HTTPException(status_code=503, detail="TX in progress")
    print(f"[audio_tx] connected rate={rate} ptt={ptt}")
    loop = asyncio.get_running_loop()
    if ptt:
        # FT8 TX: _mgr_sub(ffmpeg capture)を維持したまま aplay を起動する。
        # USBコーデックが全二重対応なら RX ffmpeg は TX 中も動作し続け、
        # TX完了後に即座に audio_sub へ再接続できる（~130ms）。
        # ffmpeg が ALSA 競合でクラッシュした場合は _ensure_sub_ready() が検出して再起動。
        # 自己CQデコード防止: TX中の capture は _mgr_sub.mute() で無音化。
        def _kill_procs_ft8():
            subprocess.run(["pkill", "-9", "direwolf"], capture_output=True)
            subprocess.run(["pkill", "-9", "aplay"],    capture_output=True)
            # _mgr_sub は kill しない — 全二重スタンバイ維持
            p = _mgr_rx.proc
            _mgr_rx.proc = None
            if p is not None:
                try: p.kill()
                except Exception: pass
                try: p.wait(timeout=0.5)
                except Exception: pass
            time.sleep(0.1)
        await loop.run_in_executor(None, _kill_procs_ft8)
        # TX中の自己CQデコード防止: ffmpegが動作中のため capture 出力を無音化
        _mgr_sub.mute(13.0)
        _ft8_tx_active = True
        result = await loop.run_in_executor(None, lambda: rigctl_cmd_priority("T 1"))
        if not result:
            _ft8_tx_active = False
            raise HTTPException(status_code=500, detail="rigctld timeout")
        radio_cache["tx"] = True
        last_ptt_state = 1
        last_heartbeat = time.time() + 60
        await asyncio.sleep(0.5)
        # aplay + plughw: 音声TXと同じ方式。plughwがレート変換を担当。
        # ffmpegをaplayに変更することでキャプチャffmpegとのALSA競合を解消
        proc = subprocess.Popen(
            ["aplay", "-D", _alsa_playback_dev, "-f", "S16_LE", "-r", str(rate), "-c", "1"],
            stdin=subprocess.PIPE, stderr=subprocess.PIPE, bufsize=0
        )
    else:
        # 音声TX: aplayで即時再生 (plughwが8000Hz→32000Hzを内部変換)
        # ffmpegはPi Zero上で起動に2〜3秒かかるためaplayを使う
        # captureプロセスを停止してALSAデバイス競合を防ぐ
        def _kill_voice():
            subprocess.run(["pkill", "-9", "direwolf"], capture_output=True)
            subprocess.run(["pkill", "-9", "aplay"],    capture_output=True)
            subprocess.run(["pkill", "-9", "arecord"],  capture_output=True)
            _mgr_sub.stop()
            p = _mgr_rx.proc
            _mgr_rx.proc = None
            if p is not None:
                try: p.kill()
                except Exception: pass
                try: p.wait(timeout=0.5)
                except Exception: pass
            time.sleep(0.3)
        await loop.run_in_executor(None, _kill_voice)
        _last_tx_debug["dev"] = _alsa_playback_dev
        _last_tx_debug["status"] = "aplay_starting"
        _last_tx_debug["chunks"] = 0
        card_name = _alsa_playback_dev.split("CARD=")[-1].split(",")[0] if "CARD=" in _alsa_playback_dev else "CODEC"
        proc = subprocess.Popen(
            ["aplay", "-D", _alsa_playback_dev, "-f", "S16_LE", "-r", str(rate), "-c", "1"],
            stdin=subprocess.PIPE, stderr=subprocess.PIPE, bufsize=0
        )
        await asyncio.sleep(0.05)
        if proc.poll() is not None:
            err = proc.stderr.read(512).decode(errors="replace").strip() if proc.stderr else ""
            print(f"[audio_tx] aplay died immediately rc={proc.returncode} err={err!r}")
            _last_tx_debug["status"] = "aplay_died_immediately"
            # IC-705 USB reset: restart rigctld in background, recovery handled in streaming loop
            if last_ptt_state == 1 and "No such device" in err:
                print(f"[{_ts()}] [audio_tx] USB reset detected — recovering in stream loop", flush=True)
                if current_model and current_cat and not _rigctld_restarting:
                    _trigger_rigctld_restart(
                        current_model, current_cat, current_baud, current_ptt, current_ptt_type,
                        release_ptt=False)
            proc = None
        else:
            _last_tx_debug["status"] = "aplay_running"
    # Streaming loop: keep reading chunks from client regardless of aplay state.
    # This holds the HTTP connection open during IC-705 USB reset recovery.
    # Chunks are written to aplay when running, discarded while CODEC is absent.
    chunk_count = 0
    _skip_check = 0  # rate-limit /proc/asound/cards checks to every N chunks
    try:
        async for chunk in request.stream():
            chunk_count += 1
            if proc is not None and proc.poll() is None:
                # aplay running — write chunk
                await loop.run_in_executor(None, proc.stdin.write, chunk)
            else:
                # RTTY TX 中は再生デバイスを RTTY に明け渡す(aplayを再起動せずチャンクは捨てる)
                if _rtty_tx_active:
                    continue
                # aplay dead or not started — check if CODEC is ready to (re)start
                _skip_check += 1
                if _skip_check < 8:
                    continue  # discard chunk, check CODEC less frequently
                _skip_check = 0
                try:
                    codec_ok = (card_name in open("/proc/asound/cards").read()
                                and bool(glob.glob("/dev/snd/controlC*")))
                except Exception:
                    codec_ok = False
                if codec_ok:
                    if proc is not None:
                        try: proc.stdin.close()
                        except Exception: pass
                        try: proc.wait(timeout=0.2)
                        except Exception: pass
                    proc = subprocess.Popen(
                        ["aplay", "-D", _alsa_playback_dev, "-f", "S16_LE", "-r", str(rate), "-c", "1"],
                        stdin=subprocess.PIPE, stderr=subprocess.PIPE, bufsize=0
                    )
                    await asyncio.sleep(0.05)
                    if proc.poll() is None:
                        print(f"[{_ts()}] [audio_tx] aplay restarted at chunk {chunk_count}", flush=True)
                        _last_tx_debug["status"] = "aplay_running"
                    else:
                        err2 = proc.stderr.read(256).decode(errors="replace").strip() if proc.stderr else ""
                        print(f"[{_ts()}] [audio_tx] aplay restart failed: {err2[:40]!r}", flush=True)
                        proc = None
                # discard this chunk regardless (next chunk will write if aplay started)
        if ptt == 0:
            _last_tx_debug["chunks"] = chunk_count
    except Exception as e:
        print(f"[audio_tx] stream: {type(e).__name__}: {e}")
    finally:
        if proc is not None:
            try:
                proc.stdin.close()
            except Exception:
                pass
            await loop.run_in_executor(None, proc.wait)
        if ptt:
            # TX完了後: ffmpegが生きていればmuteを解除して即座に再接続（~0ms）
            # ALSA競合でクラッシュしていた場合のみ再起動（最大1.5s）
            def _post_tx_restore():
                _mgr_sub._mute_until = 0.0  # 即座にunmute
                p = _mgr_sub.proc
                if p is not None and p.poll() is None:
                    print("[audio_tx] ffmpeg survived TX — instant standby")
                    return
                print("[audio_tx] ffmpeg died during TX — restarting")
                for _ in range(10):
                    proc = _mgr_sub.ensure("12000")
                    time.sleep(0.15)
                    if proc.poll() is None:
                        return
            loop.run_in_executor(None, _post_tx_restore)
            await loop.run_in_executor(None, lambda: rigctl_cmd("T 0"))
            radio_cache["tx"] = False
            last_ptt_state = 0
            last_heartbeat = time.time()
            _ft8_tx_active = False
        # APRS が動作中だった場合は direwolf を復旧
        if aprs_running:
            print("[audio_tx] restarting direwolf for APRS")
            await loop.run_in_executor(None, lambda: subprocess.run(
                ["sudo", "systemctl", "start", "direwolf"], capture_output=True))
        ae = ""
        if proc is not None:
            try: ae = proc.stderr.read(512).decode(errors="replace").strip()
            except: pass
            print(f"[audio_tx] done rc={proc.returncode} err={ae!r}")
        else:
            print(f"[audio_tx] done (proc=None, aplay never started)")
    return {"status": "ok"}


@app.get("/radio/audio_sub", dependencies=[])
async def audio_sub(request: Request, background_tasks: BackgroundTasks):
    """FT8/webft8 向け 12kHz PCM ストリーム。メイン音声と独立したプロセス+キューで動作。
    クエリパラメータ api_key も受け付ける（WebView JS fetch 互換）。"""
    from fastapi.responses import Response as FR
    qkey = request.query_params.get("api_key", "")
    hkey = request.headers.get("X-API-Key", "")
    if API_KEY and not (hmac.compare_digest(qkey or "", API_KEY) or hmac.compare_digest(hkey or "", API_KEY)):
        raise HTTPException(status_code=403, detail="Forbidden")

    rate = request.query_params.get("rate", "12000")
    if not rate.isdigit():
        rate = "12000"
    t0 = time.time()
    print(f"[audio_sub] connect rate={rate}")

    _mgr_rx.stop()  # メイン用ffmpegを停止してALSAを解放
    proc = _mgr_sub.ensure(rate)
    if proc.poll() is not None:
        print(f"[audio_sub] ffmpeg dead, restarting...")
        deadline = time.time() + 0.6
        while time.time() < deadline:
            if subprocess.run(["pgrep", "-x", "aplay"], capture_output=True).returncode != 0:
                break
            time.sleep(0.05)
        # ALSAデバイスリセットに最大1.5sかかるため150ms×10回リトライ
        for attempt in range(10):
            proc = _mgr_sub._start(rate)
            time.sleep(0.15)
            if proc.poll() is None:
                break
            print(f"[audio_sub] ffmpeg retry {attempt+1}/10")
        if proc.poll() is not None:
            time.sleep(0.05)  # stderr スレッドが最後の行を拾うのを待つ
            err = _mgr_sub.stderr_tail()
            print(f"[audio_sub] ffmpeg dead after retry: {err}")
            return FR(status_code=503, content=f"ffmpeg error: {err}")

    sid, q = _mgr_sub.subscribe(maxsize=64)
    print(f"[audio_sub] ready {time.time()-t0:.3f}s")

    def stream():
        try:
            while True:
                try:
                    data = q.get(timeout=0.2)
                    yield data
                except _queue.Empty:
                    if _mgr_sub.proc is not proc or proc.poll() is not None:
                        break
        except (GeneratorExit, BrokenPipeError, ConnectionResetError):
            pass

    def cleanup():
        _mgr_sub.unsubscribe(sid)
        print("[audio_sub] client disconnected")

    return StreamingResponse(stream(), media_type="application/octet-stream",
                             background=BackgroundTask(cleanup))


def _ft8_find_encoder(is_ft4: bool = False) -> "str | None":
    """ft8code バイナリを探す。見つからなければ None。"""
    prefix = "ft4code" if is_ft4 else "ft8code"
    candidates = [
        f"/usr/local/bin/{prefix}", f"/usr/bin/{prefix}",
        f"/usr/lib/wsjtx/{prefix}",
        f"/usr/lib/x86_64-linux-gnu/wsjtx/{prefix}",
        f"/usr/lib/aarch64-linux-gnu/wsjtx/{prefix}",
        f"/usr/lib/arm-linux-gnueabihf/wsjtx/{prefix}",
        f"/opt/wsjtx/bin/{prefix}", f"/opt/wsjtx/{prefix}",
    ]
    found = next((p for p in candidates if os.path.isfile(p)), None)
    if found:
        return found
    # which で探す
    r = subprocess.run(["which", prefix], capture_output=True, text=True)
    if r.returncode == 0 and r.stdout.strip():
        return r.stdout.strip()
    # find コマンドで全探索 (最終手段)
    try:
        r = subprocess.run(
            ["find", "/usr", "/opt", "/home", "-name", prefix, "-type", "f"],
            capture_output=True, text=True, timeout=15)
        hits = [l.strip() for l in r.stdout.splitlines() if l.strip()]
        if hits:
            return hits[0]
    except Exception:
        pass
    # ft8 prefix でも探す (ft8code が ft4code を兼ねる場合)
    if is_ft4:
        return _ft8_find_encoder(False)
    return None


def _ft8_parse_symbols(stdout: str, is_ft4: bool = False) -> "list | None":
    """ft8code/ft4code 出力からシンボルリストを取得する。失敗なら None。
    FT8: 79シンボル (0-7), FT4: 105シンボル (0-3)
    """
    max_sym  = 105 if is_ft4 else 79
    min_len  = 50
    lines = stdout.splitlines()

    # 戦略1: "Channel symbols" 行の後のデータ行を探す
    in_symbols_section = False
    for line in lines:
        low = line.lower()
        if "channel symbols" in low:
            in_symbols_section = True
            continue
        if in_symbols_section:
            stripped = line.strip()
            if not stripped:
                continue
            if stripped.startswith("Sync") or stripped.startswith("Data") or stripped.startswith("-"):
                continue
            digits = [c for c in stripped if c.isdigit()]
            if len(digits) >= min_len:
                return [int(d) for d in digits[:max_sym]]

    # 戦略2: スペース除去後に50文字以上の数字のみの行
    for line in lines:
        no_sp = line.strip().replace(" ", "")
        if len(no_sp) >= min_len and all(c.isdigit() for c in no_sp):
            return [int(c) for c in no_sp[:max_sym]]

    # 戦略3: "channel symbols" キーワード行に数字が続く場合
    for line in lines:
        low = line.lower()
        if any(kw in low for kw in ["channel symbols", "encoded message", "symbols:"]):
            after = line.split(":", 1)[-1].strip() if ":" in line else line
            digits = [c for c in after if c.isdigit()]
            if len(digits) >= min_len:
                return [int(d) for d in digits[:max_sym]]

    # 戦略4: スペース区切りトークンを整数として解釈
    max_val = 3 if is_ft4 else 7
    for line in lines:
        syms: list = []
        for tok in line.split():
            try:
                n = int(tok)
                if 0 <= n <= max_val:
                    syms.append(n)
            except ValueError:
                pass
        if len(syms) >= min_len:
            return syms[-max_sym:]

    return None


def _ft8_get_symbols(msg: str, is_ft4: bool = False) -> list:
    """ft8code/ft4code でチャンネルシンボルを取得する。
    FT8: 79シンボル (0-7)、FT4: 103シンボル (0-3)"""
    binary = _ft8_find_encoder(is_ft4)
    if binary is None:
        raise RuntimeError(
            T("ft8code/ft4code が見つかりません。\n"
              "インストール: sudo apt install wsjtx\n"
              "場所確認: find /usr /opt -name ft8code 2>/dev/null",
              "ft8code/ft4code not found.\n"
              "Install: sudo apt install wsjtx\n"
              "Locate: find /usr /opt -name ft8code 2>/dev/null"))

    result = subprocess.run([binary, msg], capture_output=True, text=True, timeout=5)
    stdout = result.stdout
    print(f"[ft8code] binary={binary} rc={result.returncode} stdout={stdout!r}")

    symbols = _ft8_parse_symbols(stdout, is_ft4=is_ft4)
    if symbols is not None:
        return symbols

    raise RuntimeError(
        T("ft8code/ft4code がシンボルを出力しませんでした。\n", "ft8code/ft4code produced no symbols.\n") +
        f"binary: {binary}\n"
        f"returncode: {result.returncode}\n"
        f"stdout: {stdout!r}\n"
        f"stderr: {result.stderr!r}")


def _ft8_symbols_to_pcm(symbols: list, audio_freq: int, rate: int, is_ft4: bool = False) -> bytes:
    """FT8/FT4 シンボル列を位相連続 S16_LE PCM に変換する。
    FT8: 8-FSK, 160ms/sym, 6.25Hz間隔, 79シンボル
    FT4: 4-FSK,  48ms/sym, 20.833Hz間隔, 105シンボル"""
    import numpy as np
    if is_ft4:
        symbol_period = 0.048        # 48ms / symbol (20.833 baud)
        tone_spacing  = 1.0 / 0.048  # 20.833 Hz
    else:
        symbol_period = 0.160        # 160ms / symbol (6.25 baud)
        tone_spacing  = 6.25         # Hz
    n_per_sym = int(round(rate * symbol_period))
    amplitude = int(14000 * _ft8_tx_gain)  # base 43% × gain multiplier
    parts: list = []
    phase = 0.0
    for sym in symbols:
        freq = audio_freq + sym * tone_spacing
        t = np.arange(n_per_sym) / rate
        wave = amplitude * np.sin(2 * np.pi * freq * t + phase)
        phase = (phase + 2 * np.pi * freq * n_per_sym / rate) % (2 * np.pi)
        parts.append(wave.astype(np.int16))
    if not parts:
        raise RuntimeError("symbol list is empty")
    return np.concatenate(parts).tobytes()


_FT8_ENCODE_BIN = next(
    (p for p in ["/usr/local/bin/ft8_encode",
                 str(_HOME_DIR / "fastapi" / "ft8_encode")]
     if os.path.isfile(p)), "")

_FT8_TX_AMPLITUDE = 14000  # ~43% of 32767 — ALC-safe level (settable via /ft8/set_tx_gain)
_ft8_tx_gain: float = 1.0  # multiplier applied to TX PCM (0.1 – 2.0)

# ─── Python FT4 エンコーダ (バイナリ不要) ────────────────────────────────────
_FT4_XOR_SEQ  = bytes([0x4A,0x5E,0x89,0xB4,0xB0,0x8A,0x79,0x55,0xBE,0x28])
_FT4_COSTAS   = [[0,1,3,2],[1,0,2,3],[2,3,1,0],[3,2,0,1]]
_FT4_GRAY     = [0,1,3,2]
_FT8_GRAY_INV = [0,1,3,2,6,4,5,7]  # FT8 tone → 3-bit value (逆 kFT8_Gray_map)
# kFTX_LDPC_generator[83][12] (ft8_lib/ft8/constants.c より)
_LDPC_G = (
    b'\x83\x29\xce\x11\xbf\x31\xea\xf5\x09\xf2\x7f\xc0',
    b'\x76\x1c\x26\x4e\x25\xc2\x59\x33\x54\x93\x13\x20',
    b'\xdc\x26\x59\x02\xfb\x27\x7c\x64\x10\xa1\xbd\xc0',
    b'\x1b\x3f\x41\x78\x58\xcd\x2d\xd3\x3e\xc7\xf6\x20',
    b'\x09\xfd\xa4\xfe\xe0\x41\x95\xfd\x03\x47\x83\xa0',
    b'\x07\x7c\xcc\xc1\x1b\x88\x73\xed\x5c\x3d\x48\xa0',
    b'\x29\xb6\x2a\xfe\x3c\xa0\x36\xf4\xfe\x1a\x9d\xa0',
    b'\x60\x54\xfa\xf5\xf3\x5d\x96\xd3\xb0\xc8\xc3\xe0',
    b'\xe2\x07\x98\xe4\x31\x0e\xed\x27\x88\x4a\xe9\x00',
    b'\x77\x5c\x9c\x08\xe8\x0e\x26\xdd\xae\x56\x31\x80',
    b'\xb0\xb8\x11\x02\x8c\x2b\xf9\x97\x21\x34\x87\xc0',
    b'\x18\xa0\xc9\x23\x1f\xc6\x0a\xdf\x5c\x5e\xa3\x20',
    b'\x76\x47\x1e\x83\x02\xa0\x72\x1e\x01\xb1\x2b\x80',
    b'\xff\xbc\xcb\x80\xca\x83\x41\xfa\xfb\x47\xb2\xe0',
    b'\x66\xa7\x2a\x15\x8f\x93\x25\xa2\xbf\x67\x17\x00',
    b'\xc4\x24\x36\x89\xfe\x85\xb1\xc5\x13\x63\xa1\x80',
    b'\x0d\xff\x73\x94\x14\xd1\xa1\xb3\x4b\x1c\x27\x00',
    b'\x15\xb4\x88\x30\x63\x6c\x8b\x99\x89\x49\x72\xe0',
    b'\x29\xa8\x9c\x0d\x3d\xe8\x1d\x66\x54\x89\xb0\xe0',
    b'\x4f\x12\x6f\x37\xfa\x51\xcb\xe6\x1b\xd6\xb9\x40',
    b'\x99\xc4\x72\x39\xd0\xd9\x7d\x3c\x84\xe0\x94\x00',
    b'\x19\x19\xb7\x51\x19\x76\x56\x21\xbb\x4f\x1e\x80',
    b'\x09\xdb\x12\xd7\x31\xfa\xee\x0b\x86\xdf\x6b\x80',
    b'\x48\x8f\xc3\x3d\xf4\x3f\xbd\xee\xa4\xea\xfb\x40',
    b'\x82\x74\x23\xee\x40\xb6\x75\xf7\x56\xeb\x5f\xe0',
    b'\xab\xe1\x97\xc4\x84\xcb\x74\x75\x71\x44\xa9\xa0',
    b'\x2b\x50\x0e\x4b\xc0\xec\x5a\x6d\x2b\xdb\xdd\x00',
    b'\xc4\x74\xaa\x53\xd7\x02\x18\x76\x16\x69\x36\x00',
    b'\x8e\xba\x1a\x13\xdb\x33\x90\xbd\x67\x18\xce\xc0',
    b'\x75\x38\x44\x67\x3a\x27\x78\x2c\xc4\x20\x12\xe0',
    b'\x06\xff\x83\xa1\x45\xc3\x70\x35\xa5\xc1\x26\x80',
    b'\x3b\x37\x41\x78\x58\xcc\x2d\xd3\x3e\xc3\xf6\x20',
    b'\x9a\x4a\x5a\x28\xee\x17\xca\x9c\x32\x48\x42\xc0',
    b'\xbc\x29\xf4\x65\x30\x9c\x97\x7e\x89\x61\x0a\x40',
    b'\x26\x63\xae\x6d\xdf\x8b\x5c\xe2\xbb\x29\x48\x80',
    b'\x46\xf2\x31\xef\xe4\x57\x03\x4c\x18\x14\x41\x80',
    b'\x3f\xb2\xce\x85\xab\xe9\xb0\xc7\x2e\x06\xfb\xe0',
    b'\xde\x87\x48\x1f\x28\x2c\x15\x39\x71\xa0\xa2\xe0',
    b'\xfc\xd7\xcc\xf2\x3c\x69\xfa\x99\xbb\xa1\x41\x20',
    b'\xf0\x26\x14\x47\xe9\x49\x0c\xa8\xe4\x74\xce\xc0',
    b'\x44\x10\x11\x58\x18\x19\x6f\x95\xcd\xd7\x01\x20',
    b'\x08\x8f\xc3\x1d\xf4\xbf\xbd\xe2\xa4\xea\xfb\x40',
    b'\xb8\xfe\xf1\xb6\x30\x77\x29\xfb\x0a\x07\x8c\x00',
    b'\x5a\xfe\xa7\xac\xcc\xb7\x7b\xbc\x9d\x99\xa9\x00',
    b'\x49\xa7\x01\x6a\xc6\x53\xf6\x5e\xcd\xc9\x07\x60',
    b'\x19\x44\xd0\x85\xbe\x4e\x7d\xa8\xd6\xcc\x7d\x00',
    b'\x25\x1f\x62\xad\xc4\x03\x2f\x0e\xe7\x14\x00\x20',
    b'\x56\x47\x1f\x87\x02\xa0\x72\x1e\x00\xb1\x2b\x80',
    b'\x2b\x8e\x49\x23\xf2\xdd\x51\xe2\xd5\x37\xfa\x00',
    b'\x6b\x55\x0a\x40\xa6\x6f\x47\x55\xde\x95\xc2\x60',
    b'\xa1\x8a\xd2\x8d\x4e\x27\xfe\x92\xa4\xf6\xc8\x40',
    b'\x10\xc2\xe5\x86\x38\x8c\xb8\x2a\x3d\x80\x75\x80',
    b'\xef\x34\xa4\x18\x17\xee\x02\x13\x3d\xb2\xeb\x00',
    b'\x7e\x9c\x0c\x54\x32\x5a\x9c\x15\x83\x6e\x00\x00',
    b'\x36\x93\xe5\x72\xd1\xfd\xe4\xcd\xf0\x79\xe8\x60',
    b'\xbf\xb2\xce\xc5\xab\xe1\xb0\xc7\x2e\x07\xfb\xe0',
    b'\x7e\xe1\x82\x30\xc5\x83\xcc\xcc\x57\xd4\xb0\x80',
    b'\xa0\x66\xcb\x2f\xed\xaf\xc9\xf5\x26\x64\x12\x60',
    b'\xbb\x23\x72\x5a\xbc\x47\xcc\x5f\x4c\xc4\xcd\x20',
    b'\xde\xd9\xdb\xa3\xbe\xe4\x0c\x59\xb5\x60\x9b\x40',
    b'\xd9\xa7\x01\x6a\xc6\x53\xe6\xde\xcd\xc9\x03\x60',
    b'\x9a\xd4\x6a\xed\x5f\x70\x7f\x28\x0a\xb5\xfc\x40',
    b'\xe5\x92\x1c\x77\x82\x25\x87\x31\x6d\x7d\x3c\x20',
    b'\x4f\x14\xda\x82\x42\xa8\xb8\x6d\xca\x73\x35\x20',
    b'\x8b\x8b\x50\x7a\xd4\x67\xd4\x44\x1d\xf7\x70\xe0',
    b'\x22\x83\x1c\x9c\xf1\x16\x94\x67\xad\x04\xb6\x80',
    b'\x21\x3b\x83\x8f\xe2\xae\x54\xc3\x8e\xe7\x18\x00',
    b'\x5d\x92\x6b\x6d\xd7\x1f\x08\x51\x81\xa4\xe1\x20',
    b'\x66\xab\x79\xd4\xb2\x9e\xe6\xe6\x95\x09\xe5\x60',
    b'\x95\x81\x48\x68\x2d\x74\x8a\x38\xdd\x68\xba\xa0',
    b'\xb8\xce\x02\x0c\xf0\x69\xc3\x2a\x72\x3a\xb1\x40',
    b'\xf4\x33\x1d\x6d\x46\x16\x07\xe9\x57\x52\x74\x60',
    b'\x6d\xa2\x3b\xa4\x24\xb9\x59\x61\x33\xcf\x9c\x80',
    b'\xa6\x36\xbc\xbc\x7b\x30\xc5\xfb\xea\xe6\x7f\xe0',
    b'\x5c\xb0\xd8\x6a\x07\xdf\x65\x4a\x90\x89\xa2\x00',
    b'\xf1\x1f\x10\x68\x48\x78\x0f\xc9\xec\xdd\x80\xa0',
    b'\x1f\xbb\x53\x64\xfb\x8d\x2c\x9d\x73\x0d\x5b\xa0',
    b'\xfc\xb8\x6b\xc7\x0a\x50\xc9\xd0\x2a\x5d\x03\x40',
    b'\xa5\x34\x43\x30\x29\xea\xc1\x5f\x32\x2e\x34\xc0',
    b'\xc9\x89\xd9\xc7\xc3\xd3\xb8\xc5\x5d\x75\x13\x00',
    b'\x7b\xb3\x8b\x2f\x01\x86\xd4\x66\x43\xae\x96\x20',
    b'\x26\x44\xeb\xad\xeb\x44\xb9\x46\x7d\x1f\x42\xc0',
    b'\x60\x8c\xc8\x57\x59\x4b\xfb\xb5\x5d\x69\x60\x00',
)


def _ftx_add_crc(p10: bytes) -> bytes:
    """payload 10バイト(77ビット) → a91 12バイト(91ビット、CRC付き)"""
    POLY, W, TOP = 0x2757, 14, 1 << 13
    a = bytearray(12)
    a[:10] = p10
    a[9] &= 0xF8  # ビット77-79 をクリア
    r = 0; ib = 0
    for b in range(82):  # 96 - 14 = 82ビット
        if b % 8 == 0:
            r ^= (a[ib] << (W - 8)); ib += 1
        r = (r << 1) ^ POLY if r & TOP else r << 1
    r &= (TOP << 1) - 1
    a[9] |= (r >> 11) & 7
    a[10] = (r >> 3) & 0xFF
    a[11] = (r << 5) & 0xFF
    return bytes(a)


def _ldpc_enc174(a91: bytes) -> bytes:
    """91ビット a91 → 174ビット LDPC codeword (22バイト)"""
    cw = bytearray(22)
    cw[:12] = a91
    cm = 0x10; ci = 11  # パリティ開始: bit91 = byte11 mask 0x10
    for row in _LDPC_G:
        ns = 0
        for j in range(12):
            x = a91[j] & row[j]
            x ^= x >> 4; x ^= x >> 2; x ^= x >> 1
            ns ^= x
        if ns & 1:
            cw[ci] |= cm
        cm >>= 1
        if not cm:
            cm = 0x80; ci += 1
    return bytes(cw)


def _ft8_pcm_to_syms(pcm_bytes: bytes, audio_freq: float, rate: int = 48000) -> "list | None":
    """FT8 PCM → 79 FT8 シンボル（FFT peak 検波）。
    FT8 の tone spacing = 1/0.160 = 6.25 Hz が FFT bin に完全整合するため精度高。"""
    import numpy as np
    pcm = np.frombuffer(pcm_bytes, dtype=np.int16).astype(np.float32)
    sps = int(0.160 * rate + 0.5)
    if len(pcm) < 79 * sps:
        return None
    segs = pcm[:79 * sps].reshape(79, sps)
    mag = np.abs(np.fft.rfft(segs, axis=1))   # shape (79, sps//2+1)
    tone_space = 1.0 / 0.160
    bins = [int(round((audio_freq + t * tone_space) * sps / rate)) for t in range(8)]
    if any(b >= mag.shape[1] for b in bins):
        return None
    return np.argmax(mag[:, bins], axis=1).tolist()


def _ft4_get_syms_python(msg: str) -> "list | None":
    """FT4 シンボルを取得。
    優先順: mode=3テキスト → mode=2テキスト/ft8code → FT8 PCM デモジュレーション → FT4変換。
    古いバイナリ（PCM のみ出力）でも PCM デモジュレーション経由で動作する。"""
    # ① ft8_encode バイナリ mode=3 (FT4シンボルをテキスト出力、新バイナリのみ)
    if os.path.isfile(_FT8_ENCODE_BIN):
        try:
            r = subprocess.run(
                [_FT8_ENCODE_BIN, msg, "1500", "48000", "3"],
                capture_output=True, timeout=5)
            if r.returncode == 0 and r.stdout:
                try:
                    out = r.stdout.decode("ascii")
                    syms = [int(x) for x in out.split() if x.isdigit()]
                    if len(syms) == 105 and all(0 <= s <= 3 for s in syms):
                        print(f"[ft4_py] OK 105 tones via binary mode=3")
                        return syms
                    print(f"[ft4_py] binary mode=3 unexpected: {out!r}")
                except UnicodeDecodeError:
                    print(f"[ft4_py] binary mode=3: old binary (PCM output) — skip text parse")
            else:
                print(f"[ft4_py] binary mode=3 failed: rc={r.returncode}")
        except Exception as e:
            print(f"[ft4_py] binary mode=3 error: {e}")

    # ② FT8 シンボル取得: mode=2テキスト / ft8code / FT8 PCM デモジュレーション
    s79 = None
    _ft8_pcm_raw = None  # PCM デモジュレーション用バイト列

    # mode=2 テキスト出力試行（新バイナリ）または PCM を保存（旧バイナリ）
    if os.path.isfile(_FT8_ENCODE_BIN):
        try:
            r = subprocess.run(
                [_FT8_ENCODE_BIN, msg, "1500", "48000", "2"],
                capture_output=True, timeout=5)
            if r.returncode == 0 and r.stdout:
                try:
                    out = r.stdout.decode("ascii")
                    tmp = [int(x) for x in out.split() if x.isdigit()]
                    if len(tmp) >= 79 and all(0 <= t <= 7 for t in tmp[:79]):
                        s79 = tmp[:79]
                        print(f"[ft4_py] FT8 symbols from binary mode=2")
                    else:
                        print(f"[ft4_py] binary mode=2 unexpected: {out!r}")
                except UnicodeDecodeError:
                    # 旧バイナリ: FT8 PCM を出力。デモジュレーションに流用
                    print(f"[ft4_py] binary mode=2: old binary PCM → will demodulate")
                    _ft8_pcm_raw = r.stdout
        except Exception as e:
            print(f"[ft4_py] binary mode=2 error: {e}")

    # ft8code
    if s79 is None:
        try:
            binary = _ft8_find_encoder(False)
            if binary:
                r = subprocess.run([binary, msg], capture_output=True, text=True, timeout=5)
                s79 = _ft8_parse_symbols(r.stdout, is_ft4=False)
                if s79:
                    print(f"[ft4_py] FT8 symbols from ft8code")
        except Exception:
            pass

    # ③ FT8 PCM デモジュレーション（旧バイナリ対応の確実フォールバック）
    if s79 is None:
        # PCM がなければ FT8 モード (is_ft4=0) で取得
        if _ft8_pcm_raw is None and os.path.isfile(_FT8_ENCODE_BIN):
            try:
                r = subprocess.run(
                    [_FT8_ENCODE_BIN, msg, "1500", "48000", "0"],
                    capture_output=True, timeout=10)
                n_exp = 79 * int(0.160 * 48000 + 0.5)
                if r.returncode == 0 and abs(len(r.stdout) // 2 - n_exp) < n_exp * 0.1:
                    _ft8_pcm_raw = r.stdout
                    print(f"[ft4_py] FT8 PCM from binary mode=0")
            except Exception as e:
                print(f"[ft4_py] binary mode=0 error: {e}")
        if _ft8_pcm_raw:
            s79 = _ft8_pcm_to_syms(_ft8_pcm_raw, 1500.0, 48000)
            if s79:
                print(f"[ft4_py] FT8 symbols via PCM demodulation → {len(s79)} syms")

    if s79 is None or len(s79) < 79:
        print(f"[ft4_py] FT8 symbols unavailable — FT4 TX not possible")
        return None

    # FT8 シンボル → FT4 シンボル変換
    try:
        data_pos = list(range(7, 36)) + list(range(43, 72))
        bits = [0] * 174; bi = 0
        for p in data_pos:
            v = _FT8_GRAY_INV[s79[p]]
            bits[bi] = (v >> 2) & 1; bits[bi+1] = (v >> 1) & 1; bits[bi+2] = v & 1
            bi += 3
        cw8 = bytearray(22)
        for i, b in enumerate(bits):
            if b:
                cw8[i // 8] |= 0x80 >> (i % 8)
        a91 = bytearray(12)
        for i in range(91):
            if cw8[i // 8] & (0x80 >> (i % 8)):
                a91[i // 8] |= 0x80 >> (i % 8)
        p10 = bytearray(a91[:10]); p10[9] &= 0xF8
        xp = bytes(p10[i] ^ _FT4_XOR_SEQ[i] for i in range(10))
        a91f = _ftx_add_crc(xp)
        cw4 = _ldpc_enc174(a91f)
        tones = [0] * 105; mask = 0x80; ib = 0
        for i in range(105):
            if i == 0 or i == 104:
                tones[i] = 0
            elif 1 <= i < 5:
                tones[i] = _FT4_COSTAS[0][i - 1]
            elif 34 <= i < 38:
                tones[i] = _FT4_COSTAS[1][i - 34]
            elif 67 <= i < 71:
                tones[i] = _FT4_COSTAS[2][i - 67]
            elif 100 <= i < 104:
                tones[i] = _FT4_COSTAS[3][i - 100]
            else:
                b = 0
                if cw4[ib] & mask: b |= 2
                mask >>= 1
                if not mask: mask = 0x80; ib += 1
                if cw4[ib] & mask: b |= 1
                mask >>= 1
                if not mask: mask = 0x80; ib += 1
                tones[i] = _FT4_GRAY[b]
        print(f"[ft4_py] OK 105 FT4 tones via FT8→FT4 conversion")
        return tones
    except Exception as e:
        print(f"[ft4_py] FT8→FT4 conversion error: {e}")
        return None


def _ft8_get_pcm(msg: str, audio_freq: int, rate: int = 12000, is_ft4: bool = False) -> bytes:
    """FT8/FT4 メッセージから S16_LE PCM を生成する。
    ft8_encode (PCM直接出力) が使えればそちらを優先。
    長さが期待値と合わない場合は Python FT4 エンコーダにフォールバック。"""
    import numpy as np
    if os.path.isfile(_FT8_ENCODE_BIN):
        result = subprocess.run(
            [_FT8_ENCODE_BIN, msg, str(float(audio_freq)), str(rate), "1" if is_ft4 else "0"],
            capture_output=True, timeout=10
        )
        if result.returncode == 0 and result.stdout:
            pcm = np.frombuffer(result.stdout, dtype=np.int16).astype(np.float32)
            n_exp = (105 * int(0.048 * rate + 0.5) if is_ft4
                     else 79 * int(0.160 * rate + 0.5))
            if abs(len(pcm) - n_exp) < n_exp * 0.3:
                peak = np.abs(pcm).max()
                if peak > 0:
                    pcm = pcm * (_FT8_TX_AMPLITUDE * _ft8_tx_gain / peak)
                return np.clip(pcm, -32767, 32767).astype(np.int16).tobytes()
            print(f"[ft8_encode] length mismatch: exp≈{n_exp} got {len(pcm)} is_ft4={is_ft4}")
        else:
            print(f"[ft8_encode] rc={result.returncode} stderr={result.stderr!r}")
    if is_ft4:
        syms = _ft4_get_syms_python(msg)
        if syms is not None:
            return _ft8_symbols_to_pcm(syms, audio_freq, rate, is_ft4=True)
        print("[ft8_get_pcm] FT4 Python encoder failed, falling back to legacy")
    return _ft8_symbols_to_pcm(_ft8_get_symbols(msg, is_ft4), audio_freq, rate, is_ft4=is_ft4)


class FT8TxRequest(BaseModel):
    msg: str
    audio_freq: int = 1500
    rate: int = 48000
    is_ft4: bool = False
    tx_mode: str = ""   # "even"/"odd"/""  (空=自動選択なし)


@app.post("/radio/ft8_tx")
async def ft8_tx(req: FT8TxRequest):
    """FT8/FT4 メッセージを送信する。ft8code で PCM 生成 → aplay で送出。"""
    global tx_in_progress, _ft8_tx_active
    if tx_in_progress or _ft8_tx_active:
        raise HTTPException(status_code=409, detail="TX in progress")
    tx_in_progress = True
    _ft8_tx_active = True
    _mgr_sub.mute(14.0)
    loop = asyncio.get_running_loop()
    try:
        # PCM生成: ft8_encode (PCM直接) または ft8code (シンボル経由)
        try:
            pcm_data = await loop.run_in_executor(
                None,
                lambda: _ft8_get_pcm(req.msg, req.audio_freq, req.rate, req.is_ft4)
            )
        except RuntimeError as enc_err:
            raise HTTPException(status_code=500, detail=str(enc_err))

        def _play():
            # 次のFT8ピリオド境界まで精密待機
            # PCM生成に時間がかかるため、ここで再計算する
            period_s = 7.5 if req.is_ft4 else FT8_PERIOD_S
            now = time.time()
            # ピリオド境界から 0.5s 以内なら現在ピリオドをそのまま使う
            # （0.001s 後に呼ばれた場合に +1 で次へ飛ばすバグを防ぐ）
            current_start = int(now / period_s) * period_s
            if now - current_start < 0.5:
                next_start = current_start
            else:
                next_start = current_start + period_s

            # tx_mode 決定優先順: リクエスト > QSO > AUTO TX > なし
            if req.tx_mode in ("even", "odd"):
                tx_mode = req.tx_mode
            elif _qso.get("active"):
                tx_mode = _qso["tx_mode"]
            elif _auto_tx.get("active"):
                tx_mode = _auto_tx["mode"]
            else:
                tx_mode = None
            if tx_mode:
                ft_period  = 7.5 if req.is_ft4 else FT8_PERIOD_S
                max_search = 8   if req.is_ft4 else 4   # FT4:8×7.5s=60s, FT8:4×15s=60s
                for _ in range(max_search):
                    if req.is_ft4:
                        pn = int((next_start % 60) / 7.5)  # 0-7
                    else:
                        pn = (int(next_start) % 60 // 15) % 4  # 0-3
                    is_even = pn % 2 == 0
                    if (tx_mode == "even" and is_even) or (tx_mode == "odd" and not is_even):
                        break
                    next_start += ft_period

            wait_sec = next_start - time.time()
            utc_at_tx = int(next_start) % 60
            print(f"[ft8_tx] waiting {wait_sec:.2f}s → TX at UTC {utc_at_tx}s (tx_mode={tx_mode})")
            # tx_pending を待機前に送信 → Androidのリストにすぐ表示（Auto TXと同じ動作）
            _ft8_broadcast({"type": "tx_pending",
                            "msg": req.msg,
                            "wait_sec": round(wait_sec, 1),
                            "utc_at_tx": utc_at_tx})
            subprocess.run(["pkill", "-9", "direwolf"], capture_output=True)
            subprocess.run(["pkill", "-9", "aplay"], capture_output=True)
            if wait_sec > 0.15:
                time.sleep(wait_sec - 0.10)
            while time.time() < next_start:
                time.sleep(0.002)
            _tx_start = time.time()
            print(f"[ft8_tx] TX START {time.strftime('%H:%M:%S', time.localtime(_tx_start))}.{int(_tx_start*1000)%1000:03d}  UTC={int(_tx_start)%60}s dev={_alsa_playback_dev}")
            rigctl_cmd("T 1")
            time.sleep(0.3)
            proc = subprocess.Popen(
                ["aplay", "-D", _alsa_playback_dev,
                 "-f", "S16_LE", "-r", str(req.rate), "-c", "1"],
                stdin=subprocess.PIPE, stderr=subprocess.PIPE
            )
            time.sleep(0.05)
            if proc.poll() is not None:
                err = proc.stderr.read(512).decode(errors="replace").strip()
                rigctl_cmd("T 0")
                raise RuntimeError(f"aplay died immediately rc={proc.returncode}: {err or 'no stderr'}")
            try:
                proc.stdin.write(pcm_data)
                proc.stdin.close()
            except BrokenPipeError:
                err = proc.stderr.read(512).decode(errors="replace").strip()
                rc = proc.wait(timeout=3)
                rigctl_cmd("T 0")
                raise RuntimeError(f"aplay BrokenPipe rc={rc}: {err or 'no stderr'}")
            proc.wait(timeout=20)
            rigctl_cmd("T 0")

        await loop.run_in_executor(None, _play)
        return {"status": "ok", "msg": req.msg, "is_ft4": req.is_ft4}
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))
    finally:
        try: rigctl_cmd("T 0")
        except Exception: pass
        tx_in_progress = False
        _ft8_tx_active = False



@app.get("/ft8/debug_encode")
async def ft8_debug_encode(msg: str = Query(default="CQ TEST JA1XXX")):
    """ft8code の生出力とシンボル解析結果を返す（TX診断用）。"""
    binary = _ft8_find_encoder(False)
    if binary is None:
        # find コマンドで全探索して結果を表示
        fr = subprocess.run(["find", "/usr", "/opt", "/home", "-name", "ft8code"],
                            capture_output=True, text=True, timeout=10)
        return {"error": "ft8code not found",
                "find_output": fr.stdout,
                "hint": "sudo apt install wsjtx"}
    try:
        r = subprocess.run([binary, msg], capture_output=True, text=True, timeout=5)
        syms = _ft8_parse_symbols(r.stdout)
        return {
            "binary": binary,
            "stdout": r.stdout,
            "stderr": r.stderr,
            "returncode": r.returncode,
            "parsed_symbols": syms,
            "symbol_count": len(syms) if syms else 0,
        }
    except Exception as e:
        return {"error": str(e)}


class StartQsoRequest(BaseModel):
    first_msg: str           # step1: DX MY GRID
    dx_call: str
    my_call: str
    tx_mode: str = "odd"
    audio_freq: int = 1500
    initial_state: int = 0   # 0=step1, 2=step2, 4=step3, 6=step4(73)
    step_snr_msg: str = ""   # step1後のSNRのみステップ (Rなし。空なら省略してstep2へ直行)
    step2_msg: str = ""      # step2: DX MY R-NN (空なら step1 返信後すぐ step3 へ)
    step3_msg: str = ""      # step3: DX MY RR73 (空なら自動生成)
    step4_msg: str = ""      # step4: DX MY 73   (空なら step3 後に done)


@app.post("/ft8/start_qso")
async def ft8_start_qso(req: StartQsoRequest):
    """QSOシーケンスを開始する。デコード一覧タップ時にAndroidから呼ばれる。"""
    global _qso, _ft8_my_call
    dx = req.dx_call.upper()
    me = req.my_call.upper()
    if me:
        _ft8_my_call = me
    step3 = req.step3_msg.upper() if req.step3_msg else f"{dx} {me} RR73"
    step4 = req.step4_msg.upper() if req.step4_msg else ""
    # initial_state: 0→step1(state=1), 1→step2snr(state=2), 2→step2(state=3), 4→step3(state=5), 6→step4(state=6)
    wait_state = {0: 1, 1: 2, 2: 3, 4: 5, 6: 6}.get(req.initial_state, 1)
    first_tx = {1: req.first_msg.upper(),
                2: req.step_snr_msg.upper() if req.step_snr_msg else (req.step2_msg.upper() if req.step2_msg else step3),
                3: req.step2_msg.upper() if req.step2_msg else step3,
                5: step3,
                6: step4 if step4 else f"{dx} {me} 73"}.get(wait_state, req.first_msg.upper())
    # v4.12: VPN 遅延でアプリのタップ(start_qso)が遅れて届き、Pi 側がすでに先のステップへ
    # 進んでいる場合は巻き戻さない(同じ相手・より前の段階の指定は無視し、送信条件だけ反映)。
    if (_qso.get("active") and _qso.get("dx_call") == dx
            and wait_state < int(_qso.get("state", 0))):
        _qso["tx_mode"] = req.tx_mode
        _qso["audio_freq"] = req.audio_freq
        _auto_tx["mode"] = req.tx_mode
        _auto_tx["audio_freq"] = req.audio_freq
        print(f"[start_qso] ignored stale request for {dx}: req_state={wait_state} < pi_state={_qso.get('state')}")
        _ft8_broadcast({"type": "qso_state", "state": "pending", "dx_call": dx,
                        "msg": _qso.get("next_msg", ""), "tx_mode": req.tx_mode})
        return {"ok": True, "ignored": "stale", **_qso}
    # extract snr_sent from step2_msg (e.g. "JA1XXX JA2YYY R-05" → "R-05")
    step2_parts = (req.step2_msg or "").upper().split()
    snr_sent = step2_parts[2] if len(step2_parts) >= 3 else ""
    _qso["active"]    = True
    _qso["dx_call"]   = dx
    _qso["my_call"]   = me
    _qso["state"]     = wait_state
    _qso["tx_mode"]   = req.tx_mode
    _qso["audio_freq"]= req.audio_freq
    _qso["step1_msg"]   = req.first_msg.upper()
    _qso["step_snr_msg"]= req.step_snr_msg.upper()
    _qso["step2_msg"]   = req.step2_msg.upper()
    _qso["step3_msg"]   = step3
    _qso["step4_msg"]   = step4
    _qso["cq_sender"]   = False   # DX指定呼び出し側: R-SNR使用
    _qso["auto_seq"]    = False   # v4.12: アプリのQSO開始(AUTO推定ではない)
    _qso["next_msg"]  = first_tx
    _qso["snr_rcvd"]   = ""
    _qso["snr_sent"]   = snr_sent
    # step2_msg の R±NN から初期ピーク値を設定（以降は改善時のみ更新）
    _initial_peak = None
    if len(step2_parts) >= 3 and step2_parts[2].startswith("R"):
        try: _initial_peak = int(step2_parts[2][1:])
        except ValueError: pass
    _qso["snr_dx_peak"] = _initial_peak
    # AUTO TX を有効化して送信を委譲
    _auto_tx["active"]    = True
    _auto_tx["msg"]       = first_tx
    _auto_tx["mode"]      = req.tx_mode
    _auto_tx["audio_freq"]= req.audio_freq
    _ft8_broadcast({"type": "qso_state", "state": "pending",
                    "dx_call": dx, "msg": first_tx, "tx_mode": req.tx_mode})
    return {"ok": True, **_qso}


@app.post("/ft8/cancel_qso")
async def ft8_cancel_qso():
    """QSOシーケンスをキャンセルする。"""
    global _qso
    _qso["active"]      = False
    _qso["state"]       = 4
    _auto_tx["active"]  = False
    return {"ok": True}


def _qso_from_auto_msg(msg: str, mode: str, audio_freq: int) -> bool:
    """v4.12: AUTO で送る「相手 自局 xxx」形式のメッセージから Pi 側 QSO を組み立てる。
    相手の応答を Pi が受信した時点で次ステップへ進める(スマホ回線の遅延を待たない)。
    3語目: グリッド/なし→レポート待ち, -NN→R-NN待ち, R-NN→RR73待ち, RR73→73待ち, 73→完了。"""
    global _ft8_my_call
    parts = msg.upper().split()
    if len(parts) < 2 or parts[0] in ("CQ", "QRZ", "DE") or parts[0].startswith("CQ_"):
        return False
    def _sh(t): return t[1:-1] if t.startswith('<') and t.endswith('>') else t
    dx, me = _sh(parts[0]), _sh(parts[1])
    w3 = parts[2] if len(parts) >= 3 else ""
    is_rep  = w3.lstrip("+-").isdigit() and len(w3) >= 2
    is_rrep = len(w3) >= 3 and w3[0] == "R" and w3[1:].lstrip("+-").isdigit()
    if w3 == "73":
        state = 6
    elif w3 in ("RR73", "RRR"):
        state = 5
    elif is_rrep:
        state = 3
    elif is_rep:
        state = 2
    else:
        state = 1      # グリッド/空 = 呼び出し → レポート待ち
    _ft8_my_call = me
    _qso.update({
        "active": True, "dx_call": dx, "my_call": me, "state": state,
        "tx_mode": mode, "audio_freq": audio_freq,
        "step1_msg": msg.upper() if state == 1 else f"{dx} {me}",
        "step_snr_msg": msg.upper() if state == 2 else "",
        # SNR は相手を受信した時点で snr_dx_peak ロジックが実測値に書き換える
        "step2_msg": msg.upper() if state == 3 else f"{dx} {me} R-10",
        "step3_msg": msg.upper() if state == 5 else f"{dx} {me} RR73",
        "step4_msg": msg.upper() if state == 6 else f"{dx} {me} 73",
        "cq_sender": state == 2,
        "next_msg": msg.upper(), "snr_rcvd": "",
        "snr_sent": w3 if (is_rep or is_rrep) else "",
        "snr_dx_peak": None,
        "auto_seq": True,
    })
    print(f"[auto_tx] Pi-side sequence: dx={dx} me={me} state={state} msg={msg!r}")
    _ft8_broadcast({"type": "qso_state", "state": "pending",
                    "dx_call": dx, "msg": msg.upper(), "tx_mode": mode})
    return True


@app.post("/ft8/auto_tx")
async def ft8_set_auto_tx(request: Request):
    """AutoTXの有効/無効とパラメータを設定する。"""
    global _auto_tx
    body = await request.json()
    active = bool(body.get("active", False))
    mode   = str(body.get("mode", "even"))
    msg    = str(body.get("msg", ""))
    freq   = int(body.get("audio_freq", 1500))
    _auto_tx["active"]     = active
    _auto_tx["mode"]       = mode
    _auto_tx["audio_freq"] = freq
    if not active:
        _auto_tx["msg"] = msg
        if _qso.get("auto_seq"):          # AUTO から組み立てた QSO は AUTO 停止で終了
            _qso["active"] = False
            _qso["auto_seq"] = False
        return {**_auto_tx}
    # v4.12: QSO 進行中に同じ相手宛のメッセージが来た場合(EVEN/ODD切替・遅れて届いた古い
    # メッセージ等)は、Pi 側で進めたステップを巻き戻さない。モード・周波数だけ反映する。
    parts = msg.upper().split()
    same_dx = (_qso.get("active") and len(parts) >= 2
               and parts[0].strip("<>") == _qso.get("dx_call", ""))
    if same_dx:
        _qso["tx_mode"] = mode
        _qso["audio_freq"] = freq
        if not _auto_tx.get("msg"):
            _auto_tx["msg"] = _qso.get("next_msg") or msg
        return {**_auto_tx, "qso_state": _qso.get("state")}
    _auto_tx["msg"] = msg
    if bool(body.get("auto_seq", True)) and not _cq_auto.get("active"):
        if _qso_from_auto_msg(msg, mode, freq):
            _auto_tx["msg"] = _qso["next_msg"]
    return {**_auto_tx}


@app.get("/ft8/auto_tx")
async def ft8_get_auto_tx():
    """AutoTX現在の状態を返す。"""
    return {**_auto_tx}


@app.post("/ft8/cq_auto")
async def ft8_cq_auto(request: Request):
    """CQ AUTO モード: CQ送信→DX返信で自動QSO→73後にCQ再開。"""
    global _cq_auto, _auto_tx, _qso, _ft8_my_call
    body = await request.json()
    if not body.get("active"):
        _cq_auto["active"] = False
        _auto_tx["active"] = False
        _qso["active"] = False
        return {"ok": True, "active": False}
    _cq_auto["active"]    = True
    _cq_auto["msg"]       = str(body.get("msg", ""))
    _cq_auto["mode"]      = str(body.get("mode", "even"))
    _cq_auto["audio_freq"]= int(body.get("audio_freq", 1500))
    _cq_auto["my_call"]   = str(body.get("my_call", ""))
    _cq_auto["my_grid"]   = str(body.get("my_grid", ""))
    if _cq_auto["my_call"]:
        _ft8_my_call = _cq_auto["my_call"].upper()
    _auto_tx["active"]    = True
    _auto_tx["msg"]       = _cq_auto["msg"]
    _auto_tx["mode"]      = _cq_auto["mode"]
    _auto_tx["audio_freq"]= _cq_auto["audio_freq"]
    print(f"[cq_auto] start: {_cq_auto['msg']} mode={_cq_auto['mode']}")
    return {**_cq_auto}


# ---------- CW send_morse (Hamlib rigctld b コマンド) ----------

_morse_sock: "Optional[socket.socket]" = None  # type: ignore
_morse_lock = threading.Lock()
_morse_sending = False
_morse_stop_event = threading.Event()


# --- FTX-1 専用のCW文字送信 ---
# ★ FTX-1 の KY は「メモリー再生」専用で、文字列を直接打鍵する機能がない。ところが Hamlib 4.7.2 の
#   FTX-1 用 send_morse は "KY0<文字列>;" を送るため、リグに受け付けられず送信されない
#   (Hamlib の開発版では KM5+KY05 に修正済み。FT-991/FT-710 等は 4.7.2 でも KM1+KY なので問題ない)。
#   そこで FTX-1 だけ、TEXTメモリー5に書き込んで(KM5)から再生する(KY05)。停止は KY00。
#   TEXTメモリー5は上書きされる。メモリー再生なので、リグ側の BK-IN が ON であること。
_FTX1_CW_SLOT = 5
_FTX1_CW_MAX = 50        # KM の1メモリーの最大文字数
_morse_gen = 0           # 送信ごとに+1。古い送信スレッドが新しい送信に割り込むのを防ぐ
_MORSE_CODE = dict(zip(
    "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789/?.,=+-:()'\"@",
    ".- -... -.-. -.. . ..-. --. .... .. .--- -.- .-.. -- -. --- .--. --.- .-. ... - ..- ...- .-- -..- "
    "-.-- --.. ----- .---- ..--- ...-- ....- ..... -.... --... ---.. ----. -..-. ..--.. .-.-.- --..-- "
    "-...- .-.-. -....- ---... -.--. -.--.- .----. .-..-. .--.-.".split()))


def _ftx1_cat(cmd: str) -> str:
    """応答の無いCATコマンドを送る。空白を含められるよう全体を \\0xNN 形式にする
    (rigctld の "W" は空白で引数を区切るため、"KM5CQ TEST;" をそのまま渡すと途中で切れる)。"""
    return _rig_send_no_reply("W " + "".join(f"\\0x{b:02X}" for b in cmd.encode("ascii")) + " 0")


def _ftx1_is_tx():
    """送信中なら True、受信中なら False、読めなければ None"""
    m = re.search(r"TX([0-2]);", _rig_query_raw("TX"))
    return None if not m else m.group(1) != "0"


def _ftx1_cw_chunks(text: str) -> list:
    """FTX-1のメモリーに入る長さ(50文字)に、単語の切れ目で分ける。
    ";" はCATの終端と解釈されるため、モールスに無い文字は取り除く。"""
    words = "".join(c if c in _MORSE_CODE else (" " if c.isspace() else "") for c in text.upper()).split()
    chunks = []
    for w in words:
        while len(w) > _FTX1_CW_MAX:
            chunks.append(w[:_FTX1_CW_MAX]); w = w[_FTX1_CW_MAX:]
        if chunks and len(chunks[-1]) + 1 + len(w) <= _FTX1_CW_MAX:
            chunks[-1] += " " + w
        elif w:
            chunks.append(w)
    return chunks


def _ftx1_cw_seconds(text: str, wpm: int) -> float:
    """text の打鍵時間(秒)。短点=1、長点=3、符号内=1、文字間=3、単語間=7"""
    dits = 0
    for c in text:
        dits += 4 if c == " " else sum(1 if e == "." else 3 for e in _MORSE_CODE[c]) + len(_MORSE_CODE[c]) + 2
    return dits * 1.2 / wpm


def _cw_seconds(text: str, wpm: int) -> float:
    """v4.50: リグ内蔵キーヤーで text を打つ時間(秒)。1文字ずつ符号の長さから計算する(最後の字間は含めない)。
    以前の「1文字=平均13短点」では、短い文で1〜2秒長く待ち、0や9の多い文では短すぎて途中で止まることがあった。
    モールスに無い文字は、長めの符号(22短点)とみなす。"""
    dits = 0
    for c in " ".join(text.split()):
        m = _MORSE_CODE.get(c)
        if c == " ":
            dits += 4
        elif m:
            dits += sum(1 if e == "." else 3 for e in m) + len(m) + 2
        else:
            dits += 22
    return max(0, dits - 3) * 1.2 / max(5, min(60, wpm))


def _ftx1_send_text(text: str, wpm: int, gen: int):
    """KM5(書き込み)→KY05(再生)で送り、送信が終わるまで待つ。"""
    def stopped():
        return _morse_stop_event.is_set() or gen != _morse_gen

    def wait_tx(want: bool, timeout: float) -> bool:
        t_end = time.time() + timeout
        while time.time() < t_end and not stopped():
            if _ftx1_is_tx() is want:
                return True
            _morse_stop_event.wait(timeout=0.1)
        return False

    for i, chunk in enumerate(_ftx1_cw_chunks(text)):
        wait_tx(False, 5.0)              # 前の送信が残っていれば終わるまで待つ(再生中のKMは避ける)
        if stopped():
            return
        _ftx1_cat(f"KM{_FTX1_CW_SLOT}{chunk};")
        if stopped():
            return
        _ftx1_cat(f"KY0{_FTX1_CW_SLOT};")
        sec = _ftx1_cw_seconds(chunk, wpm)
        t0 = time.time()
        print(f"[{_ts()}] [morse] FTX-1 KM/KY #{i + 1} chars={len(chunk)} est={sec:.1f}s", flush=True)
        if not wait_tx(True, 2.0):
            if stopped():
                if gen == _morse_gen:    # 停止が KY05 と入れ違いになった場合の保険
                    _ftx1_cat("KY00;")
            else:
                print(f"[{_ts()}] [morse] FTX-1 TX did not start (BK-IN OFF? / not CW mode?)", flush=True)
            return
        # フルブレークインでは符号の隙間で受信に戻るため、打鍵時間が過ぎるまでは
        # 受信が続いた時(単語間より十分長い)だけ終了とみなす。
        gap = max(1.0, 12 * 1.2 / wpm)
        rx_since = None
        while not stopped() and time.time() - t0 < sec + 5.0:
            tx = _ftx1_is_tx()
            now = time.time()
            if tx is False:
                rx_since = rx_since or now
                if now - t0 >= sec or now - rx_since >= gap:
                    break
            elif tx:
                rx_since = None
            _morse_stop_event.wait(timeout=0.1)


def _abort_morse():
    """実行中の send_morse を中断する（待機を即座に解除して PTT OFF）"""
    global _morse_sock, _morse_sending
    _morse_stop_event.set()
    if _is_ftx1():
        # FTX-1: Hamlib 4.7.2 の \\stop_morse("KY0;")は効かないので、再生停止を直接送る
        if _morse_sending:
            _ftx1_cat("KY00;")
        _morse_sending = False
        return
    with _morse_lock:
        s = _morse_sock
        _morse_sock = None
    if s:
        try:
            s.close()
        except Exception:
            pass
        # \stop_morse: hamlib が内部キーヤーのバッファをクリアする (FT-991 等の New CAT では KY; を送出)
        # IC-7300はこのコマンドをサポートしないため2秒タイムアウトになる。
        # アクティブなセッション停止時のみ呼ぶ（初回送信時はスキップ）。
        try:
            rigctl_cmd_priority("\\stop_morse")
        except Exception:
            pass
    _morse_sending = False


@app.post("/cw/send_morse")
def cw_send_morse(text: str = Form(...), wpm: int = Form(default=20),
                  ptt_poll: bool = Form(default=False)):
    """テキストを Hamlib send_morse (rigctld b コマンド) で CW 送信する。
    ptt_poll=True: PTT状態をポーリングして終了検出 (FT-991等 CAT PTT対応リグ向け)
    ptt_poll=False: 推定送信時間で待機 (IC-7300/IC-705等 内部キーヤー向け・デフォルト)"""
    global _morse_sock, _morse_sending, _morse_gen
    text = text.strip().upper()
    if not text:
        raise HTTPException(status_code=400, detail="empty text")
    _ftx1 = _is_ftx1()
    if _ftx1 and "BI0;" in _rig_query_raw("BI"):
        # BK-IN OFF ではメモリーを再生しても電波が出ない。黙って終わらせずアプリにエラーを返す
        print(f"[{_ts()}] [morse] FTX-1 BK-IN is OFF -> not sent", flush=True)
        raise HTTPException(status_code=409, detail="FTX-1: BK-IN is OFF")
    _abort_morse()
    _morse_gen += 1
    _gen = _morse_gen
    _morse_stop_event.clear()
    _morse_sending = True

    # 送信時間を符号の長さから計算する。余裕は、打ち始めの遅れと速度の誤差の分(Icom は小さめ)
    n_chars = sum(1 for c in text if c != ' ')
    _icom = str(current_model or "").isdigit() and 3000 <= int(current_model) <= 3999
    est_sec = _cw_seconds(text, wpm) * 1.01 + (0.2 if _icom else 0.6)

    # CW TX は常に RIG(CI-V) PTT を使用: IC-7300 等 RTS では動作しないため
    _cw_orig_ptt = current_ptt_type
    _cw_switch = (
        current_ptt_type.upper() not in ("RIG", "CAT") and
        bool(current_model) and bool(current_cat) and not _rigctld_restarting
    )

    def worker():
        global _morse_sock, _morse_sending
        sock = None
        _shifted_rx_freq = None
        _finished = False      # 時間どおりに打ち終わった(途中停止ではない)
        try:
            if _cw_switch:
                print(f"[{_ts()}] [morse] switching to RIG PTT for CW TX (was {_cw_orig_ptt})", flush=True)
                start_rigctld(current_model, current_cat, current_baud, current_ptt, "RIG")
            if not _ftx1:
                sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
                sock.settimeout(30.0)
                sock.connect(("localhost", 4532))
                with _morse_lock:
                    _morse_sock = sock
            if _cw_tx_shift_hz != 0:
                _rx = radio_cache.get("freq", 0)
                if _rx:
                    _shifted_rx_freq = _rx
                    _tx_f = _rx + _cw_tx_shift_hz
                    rigctl_cmd(f"F {_tx_f}")
                    print(f"[{_ts()}] [morse] VFO shift {_rx}->{_tx_f} ({_cw_tx_shift_hz:+d}Hz)", flush=True)
            # リグ内蔵キーヤーの速度をアプリの WPM スライダー値に合わせる。
            # Hamlib の b (send_morse) はリグの現在のキーヤー速度で打鍵するため、
            # ここで L KEYSPD を送らないとスライダーを動かしても送信速度が変わらない。
            _wpm = max(5, min(60, int(wpm)))
            _ks = rigctl_cmd(f"L KEYSPD {_wpm}")
            print(f"[{_ts()}] [morse] set KEYSPD {_wpm} -> '{_ks[:40]}'", flush=True)
            radio_cache["rig_wpm"] = _wpm
            if _ftx1:
                _ftx1_send_text(text, _wpm, _gen)
                print(f"[{_ts()}] [morse] FTX-1 done", flush=True)
                return    # 後始末は finally で行う
            sock.sendall(f"b {text}\n".encode())
            try:
                sock.recv(4096)
            except Exception:
                pass
            if ptt_poll:
                # PTTポーリングモード: PTT=1を確認してからPTT=0になるまで待機
                # FT-991等、内部キーヤー中にCAT get_pttが正しく動作するリグ向け
                print(f"[{_ts()}] [morse] ptt_poll mode, waiting TX start (wpm={wpm} chars={n_chars})", flush=True)
                tx_started = False
                for _ in range(30):  # 最大3秒待機
                    if _morse_stop_event.is_set():
                        break
                    ptt_raw = rigctl_cmd_priority("t")
                    if ptt_raw and ptt_raw.strip().split("\n")[0].strip() == "1":
                        tx_started = True
                        break
                    _morse_stop_event.wait(timeout=0.1)
                if tx_started:
                    print(f"[{_ts()}] [morse] TX started, polling until PTT=0, deadline={est_sec+5.0:.1f}s", flush=True)
                    deadline = time.time() + est_sec + 5.0
                    while time.time() < deadline and not _morse_stop_event.is_set():
                        ptt_raw = rigctl_cmd_priority("t")
                        if ptt_raw and ptt_raw.strip().split("\n")[0].strip() == "0":
                            print(f"[{_ts()}] [morse] TX ended (PTT=0)", flush=True)
                            break
                        _morse_stop_event.wait(timeout=0.5)
                    else:
                        print(f"[{_ts()}] [morse] TX stopped by user", flush=True)
                else:
                    print(f"[{_ts()}] [morse] TX never started, falling back to time wait", flush=True)
                    _morse_stop_event.wait(timeout=est_sec)
            else:
                # 時間ベースモード: 推定送信時間だけ待機
                # IC-7300/IC-705等、内部キーヤー中にCAT PTTが0を返すリグ向け
                print(f"[{_ts()}] [morse] time mode, waiting {est_sec:.1f}s (wpm={wpm} chars={n_chars})", flush=True)
                _morse_stop_event.wait(timeout=est_sec)
                if _morse_stop_event.is_set():
                    print(f"[{_ts()}] [morse] TX stopped by user", flush=True)
                else:
                    _finished = True
                    print(f"[{_ts()}] [morse] TX complete (estimated)", flush=True)
        except Exception as e:
            print(f"[{_ts()}] [morse] error: {e}", flush=True)
        finally:
            with _morse_lock:
                if _morse_sock is sock:
                    _morse_sock = None
            if sock:
                try:
                    sock.close()
                except Exception:
                    pass
            # Icom は打ち終わっていれば停止命令は不要(送ると、わずかに遅れた最後の文字を切ってしまう)
            if not _ftx1 and not (_icom and _finished):
                try:
                    rigctl_cmd_priority("\\stop_morse")
                except Exception:
                    pass
            if _shifted_rx_freq:
                try:
                    rigctl_cmd(f"F {_shifted_rx_freq}")
                    radio_cache["freq"] = _shifted_rx_freq
                    print(f"[{_ts()}] [morse] VFO restored to {_shifted_rx_freq}", flush=True)
                except Exception as e:
                    print(f"[{_ts()}] [morse] VFO restore error: {e}", flush=True)
            # 内部キーヤー使用時は T 1 を送っていないため T 0 不要
            # (IC-705/IC-7300 は内部キーヤー完了後に自動でRXへ戻る)
            if not _ftx1 or _gen == _morse_gen:    # FTX-1: 次の送信が始まっていたら消さない
                _morse_sending = False
            if _cw_switch and current_model and current_cat:
                print(f"[{_ts()}] [morse] restoring PTT to {_cw_orig_ptt}", flush=True)
                start_rigctld(current_model, current_cat, current_baud, current_ptt, _cw_orig_ptt)

    threading.Thread(target=worker, daemon=True).start()
    return {"status": "ok"}


@app.post("/cw/stop_morse")
def cw_stop_morse():
    """CW 送信を中断して PTT を解除する"""
    _abort_morse()   # \stop_morse + socket close 済み
    rigctl_cmd_priority("T 0")
    return {"status": "stopped"}


@app.get("/cw/morse_status")
def cw_morse_status():
    """send_morse が実行中かどうかを返す"""
    return {"sending": _morse_sending}


# ---------- CW USB中継 (cw_bridge.py subprocess 経由) ----------

@app.get("/cw/open")
def cw_open(port: str = "ttyACM0", delay_ms: int = 0, keying: str = ""):
    """cw_bridge.py を起動。タイムスタンプ変換はcw_bridge側で実施するためdelay_msは無視。
    keying: v5.01 "rts" / "dtr" なら、port の信号線でリグを直接打鍵する(PC キーイング)。空なら Wifi_Rig_CW Server"""
    global _cw_bridge_proc, _cw_bridge_port, _cw_bridge_keying
    keying = keying.strip().lower()
    if keying not in ("", "rts", "dtr"):
        raise HTTPException(status_code=400, detail="invalid keying")
    # パストラバーサル対策: /dev/ 配下の正当なデバイス名のみ許可する
    port = _validate_dev_name(port, "port")
    dev = f"/dev/{port}"
    # v4.20: リグのCAT/PTTと同じシリアルポートでは起動しない。CWキーヤー用ポートの既定(ttyACM0)が
    #   FTX-1等のCATポートと重なると、cw_bridge がCATのデータを横取りして rigctld が全部タイムアウトし、
    #   アプリに「リグ切断」が出続けていた(iOS接続時に毎回 /cw/open が呼ばれるため)。
    def _real(p):
        if not p:
            return ""
        p = p if p.startswith("/") else f"/dev/{p}"
        try:
            return os.path.realpath(p)
        except Exception:
            return p
    _busy = {_real(current_cat), _real(current_ptt)} - {""}
    if keying and (current_ptt_type or "").upper() in ("RIG", "CAT", "NONE"):
        _busy = {_real(current_cat)} - {""}    # CAT で PTT を送るリグでは、PTT 欄のポートは開かれていない
    if _real(dev) in _busy:
        print(f"[cw] bridge NOT started: {dev} is the rig CAT/PTT port", flush=True)
        return {"status": "skipped", "port": dev, "reason": "rig CAT/PTT port"}
    with _cw_bridge_lock:
        if (keying and _cw_bridge_proc and _cw_bridge_proc.poll() is None
                and _cw_bridge_port == dev and _cw_bridge_keying == keying):
            # ポートを開き直すと RTS/DTR が一瞬 ON になり、キーが下がることがある。動いていればそのまま使う
            return {"status": "ok", "port": dev, "keying": keying}
        if _cw_bridge_proc and _cw_bridge_proc.poll() is None:
            _cw_bridge_proc.terminate()
            try:
                _cw_bridge_proc.wait(timeout=2)
            except Exception:
                _cw_bridge_proc.kill()
        # 追跡外の既存プロセス(手動起動・前セッション残留)も kill してポート競合を防ぐ
        try:
            subprocess.run(["pkill", "-f", "cw_bridge.py"], timeout=3)
            time.sleep(0.5)
        except Exception:
            pass
        try:
            _cw_bridge_proc = subprocess.Popen(_cw_bridge_cmd(dev, keying))
            _cw_bridge_port = dev
            _cw_bridge_keying = keying
            print(f"[cw] bridge started pid={_cw_bridge_proc.pid} dev={dev} keying={keying or 'server'}")
            return {"status": "ok", "port": dev, "keying": keying}
        except Exception as e:
            print(f"[cw] bridge start failed: {e}")
            raise HTTPException(status_code=500, detail=str(e))


@app.post("/cw/close")
def cw_close():
    """cw_bridge.py を停止する"""
    global _cw_bridge_proc, _cw_bridge_port
    with _cw_bridge_lock:
        if _cw_bridge_proc and _cw_bridge_proc.poll() is None:
            _cw_bridge_proc.terminate()
            try:
                _cw_bridge_proc.wait(timeout=2)
            except Exception:
                _cw_bridge_proc.kill()
        try:
            subprocess.run(["pkill", "-f", "cw_bridge.py"], timeout=3)
        except Exception:
            pass
        _cw_bridge_proc = None
        _cw_bridge_port = ""
    return {"status": "ok"}


@app.get("/cw/status")
def cw_status():
    """cw_bridge.py の稼働状況と M5ATOM Server SYNC結果を返す"""
    with _cw_bridge_lock:
        running = bool(_cw_bridge_proc and _cw_bridge_proc.poll() is None)
    synced = False
    offset_ms = 0
    max_late_ms = 0
    if running:
        try:
            import json as _json
            with open("/tmp/cw_bridge_status.json") as _f:
                _st = _json.load(_f)
            if time.time() - _st.get("t", 0) < 15:
                synced = bool(_st.get("synced", False))
                offset_ms = float(_st.get("offset_ms", 0))
                max_late_ms = int(_st.get("max_late_ms", 0))
        except Exception:
            pass
    return {"connected": running, "synced": synced, "offset_ms": offset_ms, "max_late_ms": max_late_ms}


@app.post("/cw/key")
def cw_key(is_on: bool = Form(...)):
    """後方互換スタブ: UDP切替後は使用されない"""
    return {"status": "no_device"}


@app.get("/cw/time")
def cw_time():
    return {"ms": int(time.time() * 1000)}


@app.get("/time")
def get_time():
    """Pi の現在 Unix 時刻 (ms) を返す。Android 側クロックオフセット補正用。"""
    return {"ms": int(time.time() * 1000)}


@app.post("/admin/set_time")
async def admin_set_time(request: Request):
    """時刻を標準時間に同期する。
    1. NTP に接続できる場合: ntpdate / chronyc でインターネット標準時間と同期（最高精度）
    2. NTP 不可の場合: Android が送信した時刻（Android は通信網経由で NTP 同期済み）で代替
    FT8 デコードに必要な ±1 秒以内の精度を確保する。"""
    try:
        data = await request.json()
    except Exception:
        raise HTTPException(status_code=400, detail="Invalid JSON")
    android_ms = data.get("ms", 0)
    pi_ms_before = int(time.time() * 1000)

    # ── 方法 1: chronyc makestep (chrony インストール済みの場合) ──
    r = subprocess.run(["sudo", "-n", "chronyc", "makestep"], capture_output=True, timeout=8)
    if r.returncode == 0:
        drift_ms = pi_ms_before - int(time.time() * 1000)
        print(f"[{_ts()}] [set_time] NTP(chrony) ok drift≈{drift_ms:+d}ms", flush=True)
        return {"ok": True, "source": "ntp_chrony", "drift_ms": drift_ms}

    # ── 方法 2: ntpdate (ntpdate インストール済みの場合) ──
    for srv in ["pool.ntp.org", "ntp.nict.jp"]:
        r = subprocess.run(["sudo", "-n", "ntpdate", "-s", srv], capture_output=True, timeout=8)
        if r.returncode == 0:
            drift_ms = pi_ms_before - int(time.time() * 1000)
            print(f"[{_ts()}] [set_time] NTP(ntpdate/{srv}) ok drift≈{drift_ms:+d}ms", flush=True)
            return {"ok": True, "source": f"ntp_ntpdate/{srv}", "drift_ms": drift_ms}

    # ── 方法 3: timedatectl set-ntp true で即時同期要求 ──
    r = subprocess.run(["sudo", "-n", "timedatectl", "set-ntp", "true"], capture_output=True, timeout=5)
    if r.returncode == 0:
        time.sleep(2)
        drift_ms = pi_ms_before - int(time.time() * 1000)
        print(f"[{_ts()}] [set_time] NTP(timedatectl) requested drift≈{drift_ms:+d}ms", flush=True)
        return {"ok": True, "source": "ntp_timedatectl", "drift_ms": drift_ms}

    # ── 方法 4: フォールバック — Android 端末の時刻で設定 ──
    # date -s "@timestamp" 形式は常に UTC で解釈されるためタイムゾーン問題を回避できる
    if not android_ms:
        return {"ok": False, "source": "none", "drift_ms": 0}
    ts_sec = android_ms // 1000
    drift_ms = android_ms - pi_ms_before
    r = subprocess.run(["sudo", "-n", "date", "-s", f"@{ts_sec}"], capture_output=True, timeout=5)
    ok = r.returncode == 0
    import datetime as _dt
    date_str = _dt.datetime.fromtimestamp(ts_sec, tz=_dt.timezone.utc).strftime("%Y-%m-%d %H:%M:%S UTC")
    print(f"[{_ts()}] [set_time] Android fallback drift={drift_ms:+d}ms set={date_str} ok={ok}", flush=True)
    return {"ok": ok, "source": "android", "drift_ms": drift_ms}


# ---------- APRS ----------

def encode_ax25_addr(callsign: str, ssid: int, last: bool) -> bytes:
    call = callsign.upper().ljust(6)[:6]
    addr = bytearray()
    for c in call:
        addr.append(ord(c) << 1)
    ssid_byte = 0x60 | ((ssid & 0x0F) << 1)
    if last:
        ssid_byte |= 0x01
    addr.append(ssid_byte)
    return bytes(addr)


def build_ax25_ui_frame(src_call, src_ssid, dest_call, dest_ssid, path, info):
    addrs = bytearray()
    addrs += encode_ax25_addr(dest_call, dest_ssid, last=False)
    last_src = (len(path) == 0)
    addrs += encode_ax25_addr(src_call, src_ssid, last=last_src)
    for i, p in enumerate(path):
        call, ssid = (p.split("-", 1)[0], int(p.split("-", 1)[1])) if "-" in p else (p, 0)
        addrs += encode_ax25_addr(call, ssid, last=(i == len(path) - 1))
    frame = bytearray()
    frame += addrs
    frame.append(0x03)
    frame.append(0xF0)
    frame += info.encode("ascii")
    return bytes(frame)


def kiss_wrap(ax25_frame: bytes) -> bytes:
    FEND, FESC, TFEND, TFESC = 0xC0, 0xDB, 0xDC, 0xDD
    out = bytearray([FEND, 0x00])
    for b in ax25_frame:
        if b == FEND:
            out.extend([FESC, TFEND])
        elif b == FESC:
            out.extend([FESC, TFESC])
        else:
            out.append(b)
    out.append(FEND)
    return bytes(out)


def _kiss_unescape(data: bytes) -> bytes:
    FEND, FESC, TFEND, TFESC = 0xC0, 0xDB, 0xDC, 0xDD
    out = bytearray()
    i = 0
    while i < len(data):
        b = data[i]
        if b == FESC and i + 1 < len(data):
            nxt = data[i + 1]
            if nxt == TFEND:
                out.append(FEND); i += 2; continue
            elif nxt == TFESC:
                out.append(FESC); i += 2; continue
        out.append(b)
        i += 1
    return bytes(out)


def _decode_ax25_addr(b: bytes):
    call = "".join(chr(c >> 1) for c in b[:6]).strip()
    ssid = (b[6] >> 1) & 0x0F
    last = bool(b[6] & 0x01)
    return call, ssid, last


def _decode_ax25_frame(frame: bytes):
    """KISSアンエスケープ済みのAX.25フレームをデコードし、送信元コールサイン/パス/情報部を返す。"""
    pos = 0
    addrs = []
    while True:
        if pos + 7 > len(frame):
            return None
        call, ssid, last = _decode_ax25_addr(frame[pos:pos + 7])
        addrs.append((call, ssid))
        pos += 7
        if last or len(addrs) > 10:
            break
    if len(addrs) < 2 or pos + 2 > len(frame):
        return None
    pos += 2  # control + PID
    info = frame[pos:]
    dest_call, _ = addrs[0]
    src_call, src_ssid = addrs[1]
    path = addrs[2:]
    try:
        info_str = info.decode("ascii", errors="replace")
    except Exception:
        info_str = ""
    return {
        "src": f"{src_call}-{src_ssid}" if src_ssid else src_call,
        "dest": dest_call,
        "path": [f"{c}-{s}" if s else c for c, s in path],
        "info": info_str,
    }


def _parse_mic_e(dest6: str, info: str) -> dict | None:
    """Mic-E形式の位置情報デコード (APRS Protocol Reference §10)。"""
    try:
        if len(dest6) < 6 or len(info) < 9:
            return None

        def _df(ch):
            ch = ch.upper()
            if '0' <= ch <= '9': return int(ch), 0
            if 'A' <= ch <= 'J': return ord(ch) - ord('A'), 1
            if 'P' <= ch <= 'Y': return ord(ch) - ord('P'), 1
            return 0, 0

        d1, _  = _df(dest6[0])
        d2, _  = _df(dest6[1])
        d3, _  = _df(dest6[2])
        d4, ns = _df(dest6[3])   # N/S: 1=North
        d5, lo = _df(dest6[4])   # 経度オフセット: 1=+100°
        d6, ew = _df(dest6[5])   # E/W: 1=East

        # D1=緯度度の十の位, D2=一の位, D3=分の十の位, D4=分の一の位, D5=分の0.1, D6=分の0.01
        lat_deg = d1 * 10 + d2
        lat_min = d3 * 10 + d4 + d5 / 10.0 + d6 / 100.0
        lat = lat_deg + lat_min / 60.0
        if not ns:
            lat = -lat

        lon_d  = ord(info[1]) - 28
        lon_m  = ord(info[2]) - 28
        lon_mh = ord(info[3]) - 28

        if lo:
            lon_d += 100
        if 180 <= lon_d <= 189:
            lon_d -= 80
        elif 190 <= lon_d <= 199:
            lon_d -= 190
        if lon_m >= 60:
            lon_m -= 60

        lon = lon_d + (lon_m + lon_mh / 100.0) / 60.0
        # FTX-1 firmware bug: D6 uses plain digit ('0'-'9') instead of P-Y range for East.
        # When lo=1 and D6 is a plain digit, the East flag is missing — treat as East.
        ch6 = dest6[5].upper()
        if not ew:
            if not (lo and '0' <= ch6 <= '9'):
                lon = -lon

        # Mic-E info layout: [0]=DTI [1-3]=lon deg/min/mh [4-6]=speed/course [7]=sym_code [8]=sym_table
        sym_code  = info[7]
        sym_table = info[8]
        raw_comment = info[9:].strip() if len(info) > 9 else ""
        # 先頭のエンコードバイト(/'_6 等のYaesステータスコード/アルチチュードエンコード)を除去し
        # 最初のアルファベットから後を表示用コメントとする
        idx = next((i for i, c in enumerate(raw_comment) if c.isalpha()), -1)
        comment = raw_comment[idx:].strip() if idx >= 0 else ""

        print(f"[APRS/mic-e] dest6={repr(dest6)} lat={round(lat,4)} lon={round(lon,4)} sym={repr(sym_table+sym_code)}", flush=True)
        return {
            "lat": round(lat, 6),
            "lon": round(lon, 6),
            "symbol": sym_table + sym_code,
            "comment": comment[:40],
        }
    except Exception:
        return None


def _parse_aprs_position(info: str, dest: str = "") -> dict | None:
    """APRS位置情報デコード。非圧縮形式 (!/=/@) および Mic-E に対応。"""
    if not info:
        return None
    dti = info[0]
    # Mic-E (バックティック/アポストロフィDTI)
    if dti in ('`', "'", '\x1c', '\x1d'):
        return _parse_mic_e(dest, info) if dest else None
    body = info[1:]
    if dti in ("/", "@"):
        if len(body) < 7:
            return None
        body = body[7:]  # タイムスタンプ(7文字)を読み飛ばす
    elif dti not in ("!", "="):
        return None
    if len(body) < 19:
        return None
    lat_str, sym_table, lon_str, sym_code = body[0:8], body[8], body[9:18], body[18]
    comment = body[19:]
    try:
        lat = int(lat_str[0:2]) + float(lat_str[2:7]) / 60.0
        if lat_str[7] == "S":
            lat = -lat
        lon = int(lon_str[0:3]) + float(lon_str[3:8]) / 60.0
        if lon_str[8] == "W":
            lon = -lon
    except (ValueError, IndexError):
        return None
    return {"lat": lat, "lon": lon, "symbol": sym_table + sym_code, "comment": comment.strip()}


def _record_heard(ax: dict):
    global aprs_notify_queue
    info = ax["info"]
    pos = _parse_aprs_position(info, dest=ax.get("dest", ""))
    now = time.time()
    entry = {
        "call": ax["src"],
        "path": ax["path"],
        "lat": pos["lat"] if pos else None,
        "lon": pos["lon"] if pos else None,
        "symbol": pos["symbol"] if pos else None,
        "comment": (pos["comment"] if pos else info)[:40],
        "heard_at": now,
    }
    with aprs_heard_lock:
        aprs_heard[:] = [e for e in aprs_heard if e["call"] != entry["call"]]
        aprs_heard.insert(0, entry)
        del aprs_heard[100:]

        # ★ 無線機のようなビーコン受信ポップアップ用。同一局は heard_suppress_sec
        #   経過するまで再通知しない(頻繁なビーコンでポップアップが連発しないように)。
        last = _aprs_notify_last.get(entry["call"], 0)
        if now - last >= aprs_notify_suppress_sec:
            _aprs_notify_last[entry["call"]] = now
            aprs_notify_queue.append(entry)
            del aprs_notify_queue[:-10]
            aprs_notify_queue_android.append(entry)
            del aprs_notify_queue_android[:-10]

    fmt = repr(info[0]) if info else "?"
    sym = pos["symbol"] if pos else "none"
    print(f"[APRS/rx] heard {entry['call']} pos={'yes' if pos else 'no'} dti={fmt} symbol={repr(sym)}", flush=True)


def _handle_kiss_frame(raw: bytes):
    if not raw or (raw[0] & 0x0F) != 0x00:
        return  # ポート/コマンドニブルが0(データフレーム)以外は無視
    frame = _kiss_unescape(raw[1:])
    ax = _decode_ax25_frame(frame)
    if ax is not None:
        _record_heard(ax)


def _aprs_rx_loop():
    """direwolfのKISSポートに接続し続け、受信パケットをデコードしてaprs_heardに記録する。
    TX方式(DireWolf/FTX-1)やTXの有無に関わらず、direwolfが起動していればこれだけで受信を拾える。"""
    global aprs_rx_running
    print("[APRS/rx] monitor thread started", flush=True)
    while aprs_rx_running:
        s = None
        buf = bytearray()
        try:
            s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
            s.settimeout(2.0)
            port = _aprs_rx_port()
            s.connect((KISS_HOST, port))
            s.settimeout(1.0)
            print(f"[APRS/rx] KISS connected port={port}", flush=True)
            while aprs_rx_running:
                try:
                    chunk = s.recv(1024)
                except socket.timeout:
                    if _aprs_rx_port() != port:
                        break  # 受信方式が変わった(自作<->direwolf)。接続先を切り替える
                    continue
                if not chunk:
                    break
                buf.extend(chunk)
                FEND = 0xC0
                while True:
                    try:
                        start = buf.index(FEND)
                    except ValueError:
                        buf.clear()
                        break
                    try:
                        end = buf.index(FEND, start + 1)
                    except ValueError:
                        del buf[:start]
                        break
                    frame_bytes = bytes(buf[start + 1:end])
                    del buf[:end]
                    if frame_bytes:
                        try:
                            _handle_kiss_frame(frame_bytes)
                        except Exception as e:
                            print(f"[APRS/rx] decode error: {e}", flush=True)
        except Exception as e:
            print(f"[APRS/rx] connect error: {e}", flush=True)
        finally:
            if s:
                try:
                    s.close()
                except Exception:
                    pass
        if aprs_rx_running:
            time.sleep(2.0)
    print("[APRS/rx] monitor thread stopped", flush=True)


def _write_rx_only_direwolf_conf(baud: int, sound_device: str):
    """PTT/MYCALL無しの受信専用direwolf設定(FTX-1内蔵モデムTX中/APRS停止中でも受信だけは続ける用)。
    ★ ADEVICE は "ADEVICE <入力> <出力>" の順。TX用conf(ADEVICE null {device})は入力=null
      (=受信オーディオを一切読まない)になっていたため、受信専用confでは逆に出力側をnullにする。"""
    modem = 9600 if baud == 9600 else 1200
    if sound_device.startswith("hw:"):
        sound_device = "plug" + sound_device   # v4.20: hw: はレート/ch変換なしで開けないことがある
    # v4.20: ステレオで取り込み、左(Main)・右(Sub)を両方復号する(自作デコーダと同じ)。
    #   モノラル取込だと左右が平均され、M/SでSubが別周波数のときMain側が復号できなかった。
    conf = (f"ADEVICE {sound_device} null\nACHANNELS 2\n"
            f"CHANNEL 0\nMODEM {modem}\nCHANNEL 1\nMODEM {modem}\n")
    if modem == 9600:
        conf += "ARATE 48000\n"
    conf += "KISSPORT 8001\nAGWPORT 8050\n"
    _atomic_write(str(_HOME_DIR / "direwolf.conf"), conf)


def _apply_tx_conf_rx_mode():
    """DireWolf送信中に受信方式が変わった時、direwolf.conf の入力(ADEVICE)を合わせて再起動する。"""
    global _aprs_tx_conf_text
    if not _aprs_tx_conf_text:
        return
    want = _tx_conf_for_rx_mode(_aprs_tx_conf_text)
    try:
        cur = (_HOME_DIR / "direwolf.conf").read_text()
    except Exception:
        cur = ""
    if cur.strip() != want.strip():
        _atomic_write(str(_HOME_DIR / "direwolf.conf"), want)
        subprocess.run(["sudo", "systemctl", "restart", "direwolf"], capture_output=True)
        print(f"[APRS] direwolf TX conf input -> {'null(own rx)' if aprs_rx_decoder == 'own' else 'device'}", flush=True)
        _wait_direwolf_kiss_ready(15.0)


def _ensure_aprs_rx(cfg: "AprsConfig"):
    """受信監視スレッド/デコーダのRX待受状態を、現在のTX状況と受信方式に合わせて整える。
    バックグラウンドスレッドから呼ぶこと(direwolf再起動を伴う場合があるため)。
    v4.12: 受信方式(aprs_rx_decoder)
      own      : 自作デコーダ(1200=AFSK / 9600=G3RUH)。DireWolfで送信する間だけ止める。
      direwolf : 受信専用direwolf(1200/9600)。
      off      : 受信デコードしない(DireWolf送信は従来どおり動く)。"""
    global aprs_rx_running, aprs_rx_thread, _aprs_direwolf_conf_kind, _aprs_dw_watchdog_thread
    mode = aprs_rx_decoder
    # DireWolf-TXが稼働中はそちらのフル設定(PTT/MYCALL込み)がそのまま受信も兼ねる。
    # それ以外(FTX-1内蔵モデムTX中 or APRS停止中)は受信専用にする。
    need_own_rx_conf = cfg.use_rig_modem or not aprs_running
    if not cfg.enabled or mode == "off":
        aprs_rx_running = False
        _set_dw_flag(None)
        _stop_own_aprs_rx()
        if need_own_rx_conf and _aprs_direwolf_conf_kind and _aprs_direwolf_conf_kind[0] == "rx":
            subprocess.run(["sudo", "systemctl", "stop", "direwolf"], capture_output=True)
            subprocess.run(["pkill", "-9", "direwolf"], capture_output=True)
            _aprs_direwolf_conf_kind = None
        return

    if mode == "own":
        # 自作デコーダ(aprs_afsk1200.py)。KISS互換(8002)で配信するので受信処理はそのまま。
        # v4.12: DireWolfで送信中も、direwolf を送信専用(入力null)にして自作デコーダで受信を続ける。
        _set_dw_flag(None)
        if need_own_rx_conf:
            if _aprs_direwolf_conf_kind != ("own", 1200):
                subprocess.run(["sudo", "systemctl", "stop", "direwolf"], capture_output=True)
                subprocess.run(["pkill", "-9", "direwolf"], capture_output=True)
                _aprs_direwolf_conf_kind = ("own", 1200)
        else:
            _apply_tx_conf_rx_mode()
        _start_own_aprs_rx(cfg.sound_device, cfg.baud)
        _wait_direwolf_kiss_ready(5.0, OWN_KISS_PORT)
        _start_aprs_rx_thread_if_needed()
        return
    _stop_own_aprs_rx()
    if not need_own_rx_conf:
        _apply_tx_conf_rx_mode()  # 送信中のdirewolfに受信も任せる(入力を取込デバイスに戻す)
    # 受信方式=DireWolf かつ受信専用の時だけ、SPK配信中も direwolf(stdin) で受信を続ける
    _set_dw_flag(cfg.baud if need_own_rx_conf else None)

    if need_own_rx_conf and _aprs_direwolf_conf_kind != ("rx", cfg.baud):
        dev = (cfg.sound_device or "").strip()
        if not dev:
            _load_alsa_devices()
            dev = _alsa_capture_dev
        dev = _resolve_alsa_dev(dev)
        _write_rx_only_direwolf_conf(cfg.baud, dev)
        subprocess.run(["sudo", "systemctl", "restart", "direwolf"], capture_output=True)
        _aprs_direwolf_conf_kind = ("rx", cfg.baud)
        _wait_direwolf_kiss_ready(15.0)
    if need_own_rx_conf and not (_aprs_dw_watchdog_thread and _aprs_dw_watchdog_thread.is_alive()):
        _aprs_dw_watchdog_thread = threading.Thread(target=_aprs_dw_watchdog, daemon=True)
        _aprs_dw_watchdog_thread.start()

    _start_aprs_rx_thread_if_needed()


# ---------------------------------------------------------------------------
# v4.12: DireWolf不要の APRS 受信デコーダ (AFSK 1200bps)
#   aprs_afsk1200.py を別プロセスで起動する。arecordでUSBオーディオを取り込み、
#   復号したAX.25フレームを DireWolf と同じ KISS(TCP 8001) で配信する(受信専用)。
#   - 音声配信(SPK/FT8)が始まると _FfmpegMgr が取込デバイス確保のため停止させる。
#   - 取込が空いたら _aprs_own_watchdog が自動で再起動する(DireWolf時代は手動復帰だった)。
#   - ソースはこの下の _APRS_DECODER_SRC に埋め込み、起動時に ~/aprs_afsk1200.py へ書き出す
#     (アプリの Update Pi は api.py だけを送るため、別ファイル配布を不要にする)。
# ---------------------------------------------------------------------------
_aprs_own_proc = None
_aprs_own_device = None
_aprs_own_wanted = False
_aprs_own_watchdog_thread = None
_aprs_own_lock = threading.Lock()
_APRS_DECODER_PATH = _HOME_DIR / "aprs_afsk1200.py"


_APRS_OWN_FLAG = _HOME_DIR / ".aprs_own_rx"  # 自作APRS受信が有効な間だけ置く(音声側プロセスのタップ判定用)
#   v4.12: 中身はボーレート("1200"/"9600")。空(旧版)は1200扱い。
_aprs_own_baud = 1200

# v4.12: 受信デコード方式 own(自作デコーダ) / direwolf / off。アプリ・M5から切り替え、Pi再起動後も保持する。
_APRS_RX_MODE_FILE = _HOME_DIR / ".aprs_rx_decoder"
_APRS_RX_MODES = ("own", "direwolf", "off")


def _load_aprs_rx_mode() -> str:
    try:
        m = _APRS_RX_MODE_FILE.read_text(encoding="utf-8").strip()
        return m if m in _APRS_RX_MODES else "own"
    except Exception:
        return "own"


aprs_rx_decoder = _load_aprs_rx_mode()
_aprs_tx_conf_text = None   # DireWolf送信用の direwolf.conf (受信専用confで上書きした後に戻すため)
_aprs_dw_watchdog_thread = None


def _set_aprs_rx_mode(mode: str) -> bool:
    """方式を保存する。変わった時だけ True。"""
    global aprs_rx_decoder
    mode = (mode or "").strip().lower()
    if mode not in _APRS_RX_MODES or mode == aprs_rx_decoder:
        return False
    aprs_rx_decoder = mode
    try:
        _atomic_write(str(_APRS_RX_MODE_FILE), mode + "\n")
    except Exception as e:
        print(f"[APRS] save rx_decoder failed: {e}", flush=True)
    print(f"[APRS] rx decoder -> {mode}", flush=True)
    return True


_APRS_DW_FLAG = _HOME_DIR / ".aprs_dw_rx"  # v4.12: 受信方式=DireWolf の受信専用が有効な間だけ置く(中身はボーレート)


def _set_dw_flag(baud):
    """baud=None で消す。音声側プロセスのタップが、SPK配信中に direwolf(stdin) を動かす判定に使う。"""
    try:
        if baud:
            _APRS_DW_FLAG.write_text("9600" if baud == 9600 else "1200")
        else:
            _APRS_DW_FLAG.unlink()
    except Exception:
        pass


def _aprs_tap_want():
    """SPK配信中のタップで動かすデコーダ: ("own"|"dw"|None, baud)"""
    b = _own_flag_baud()
    if b:
        return ("own", b)
    try:
        t = _APRS_DW_FLAG.read_text().strip()
        return ("dw", 9600 if t == "9600" else 1200)
    except Exception:
        return (None, 0)


def _own_flag_baud() -> int:
    """自作受信フラグのボーレート(フラグ無し=0)。音声側プロセス(タップ)からも呼ぶ。"""
    try:
        t = _APRS_OWN_FLAG.read_text().strip()
    except Exception:
        return 0
    return 9600 if t == "9600" else 1200


def _aprs_dw_watchdog():
    """v4.12: 受信方式=direwolf の時、SPK音声配信で止められた受信専用direwolfを、
    取込が空いたら再起動する(自作デコーダの _aprs_own_watchdog と同じ考え方)。"""
    idle = 0
    while (aprs_rx_decoder == "direwolf" and _aprs_direwolf_conf_kind
           and _aprs_direwolf_conf_kind[0] == "rx"):
        time.sleep(3.0)
        if subprocess.run(["pgrep", "-x", "direwolf"], capture_output=True).returncode == 0:
            idle = 0
            continue
        if _other_capture_active():
            idle = 0
            continue
        idle += 1
        if idle >= 2 and _aprs_direwolf_conf_kind and _aprs_direwolf_conf_kind[0] == "rx":
            print("[APRS/dw] restarting rx-only direwolf", flush=True)
            subprocess.run(["sudo", "systemctl", "restart", "direwolf"], capture_output=True)
            idle = 0


def _kill_own_aprs_decoder(arecord_only: bool = False):
    """取込デバイスを空けるため自作デコーダ(とそのarecord)を即座に止める。
    別プロセス(8211音声側)からも止められるよう pkill で行う。再開は watchdog に任せる。"""
    if arecord_only:
        # 取込デバイスを掴む arecord 方式だけ止める(音声配信タップの --stdin 方式は残す)
        subprocess.run(["pkill", "-9", "-f", "aprs_afsk1200.py --kiss-port [0-9]+ --device"],
                       capture_output=True)
    else:
        subprocess.run(["pkill", "-9", "-f", "aprs_afsk1200.py"], capture_output=True)
    subprocess.run(["pkill", "-9", "-f", "aprsrx_arecord"], capture_output=True)


def _write_aprs_decoder_file():
    try:
        cur = _APRS_DECODER_PATH.read_text(encoding="utf-8")
    except Exception:
        cur = ""
    if cur != _APRS_DECODER_SRC:
        _atomic_write(str(_APRS_DECODER_PATH), _APRS_DECODER_SRC)


def _other_capture_active() -> bool:
    """音声配信(ffmpeg -f alsa)やFT8取込(arecord)が動いていればTrue。
    自作デコーダの arecord は exec -a で aprsrx_arecord と名乗るので含まれない。"""
    for pat in ("ffmpeg .*-f alsa", "^arecord "):
        if subprocess.run(["pgrep", "-f", pat], capture_output=True).returncode == 0:
            return True
    return False


def _own_aprs_alive() -> bool:
    p = _aprs_own_proc
    return p is not None and p.poll() is None


def _spawn_own_aprs_locked():
    global _aprs_own_proc
    _write_aprs_decoder_file()
    import sys as _sys
    cmd = [_sys.executable, str(_APRS_DECODER_PATH), "--kiss-port", str(OWN_KISS_PORT),
           "--device", _aprs_own_device,
           "--rate", "48000" if _aprs_own_baud == 9600 else "16000", "--baud", str(_aprs_own_baud)]
    log = open(str(_HOME_DIR / "aprs_rx.log"), "ab")
    _aprs_own_proc = subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT,
                                      start_new_session=True)
    print(f"[APRS/own] decoder started pid={_aprs_own_proc.pid} dev={_aprs_own_device} baud={_aprs_own_baud}", flush=True)


def _start_own_aprs_rx(sound_device: str, baud: int = 1200):
    global _aprs_own_wanted, _aprs_own_device, _aprs_own_watchdog_thread, _aprs_own_baud
    baud = 9600 if baud == 9600 else 1200
    # ★ FTX-1内蔵モデム設定などでは sound_device が空で届く。その場合はSPK音声と同じ
    #   取込デバイス(RIG CONNECTで選んだもの)を使う。
    if not (sound_device or "").strip():
        _load_alsa_devices()
        sound_device = _alsa_capture_dev
    sound_device = _resolve_alsa_dev(sound_device)
    with _aprs_own_lock:
        if (_aprs_own_device != sound_device or _aprs_own_baud != baud) and _own_aprs_alive():
            _kill_own_aprs_decoder(arecord_only=True)
            time.sleep(0.2)
        _aprs_own_device = sound_device
        _aprs_own_baud = baud
        _aprs_own_wanted = True
        try:
            _write_aprs_decoder_file()
            _APRS_OWN_FLAG.write_text(str(baud))
        except Exception:
            pass
        if not _own_aprs_alive() and not _other_capture_active():
            _spawn_own_aprs_locked()
        if not (_aprs_own_watchdog_thread and _aprs_own_watchdog_thread.is_alive()):
            _aprs_own_watchdog_thread = threading.Thread(target=_aprs_own_watchdog, daemon=True)
            _aprs_own_watchdog_thread.start()


def _stop_own_aprs_rx():
    """DireWolf-TX へ切替/APRS OFF 時。KISS(8001)とデバイスを direwolf に明け渡す。"""
    global _aprs_own_wanted, _aprs_direwolf_conf_kind
    with _aprs_own_lock:
        was = _aprs_own_wanted or _own_aprs_alive()
        _aprs_own_wanted = False
        try:
            _APRS_OWN_FLAG.unlink()
        except Exception:
            pass
        if was:
            _kill_own_aprs_decoder()
            if _aprs_direwolf_conf_kind == ("own", 1200):
                _aprs_direwolf_conf_kind = None
            print("[APRS/own] decoder stopped", flush=True)


def _aprs_own_watchdog():
    """音声配信等で止められた自作デコーダを、取込が空いたら再起動する。"""
    idle = 0
    while _aprs_own_wanted:
        time.sleep(3.0)
        if not _aprs_own_wanted:
            break
        if _own_aprs_alive():
            idle = 0
            continue
        if _other_capture_active():
            idle = 0
            continue
        idle += 1
        if idle >= 2:  # 取込が空いてから約6秒待って再開(音声配信のつなぎ直し中に奪わない)
            with _aprs_own_lock:
                if _aprs_own_wanted and not _own_aprs_alive():
                    _spawn_own_aprs_locked()
            idle = 0


_APRS_DECODER_SRC = r'''#!/usr/bin/env python3
"""
aprs_afsk1200.py - DireWolf不要の APRS (AX.25 AFSK 1200bps) 受信デコーダ
WifiRigCTRL (Raspberry Pi / FastAPI) 組み込み用。依存は numpy のみ。

処理の流れ:
  音声(int16/float, 16k/48kHz 等) → バンドパス → マーク(1200Hz)/スペース(2200Hz)検波
  → 複数デコーダ並列(スペース側ゲイン違い = エンファシス補正) → DPLLクロック再生
  → NRZI復号 → HDLC(フラグ検出/ビットアンスタッフィング) → FCS検査
  → AX.25解析 → APRS解析(非圧縮/圧縮/Mic-E/オブジェクト/アイテム/ステータス/メッセージ)

使い方(単体):
  arecord -D plughw:1,0 -r 16000 -f S16_LE -c 1 -t raw | python3 aprs_afsk1200.py --rate 16000
  python3 aprs_afsk1200.py --wav test.wav
  → 1パケット1行のJSONを標準出力へ

組み込み:
  dec = AprsDecoder(sample_rate=16000, on_packet=callback)
  dec.feed(int16_numpy_array)   # 音声チャンクを逐次投入
"""
from __future__ import annotations

import json
import math
import sys
import time
from dataclasses import dataclass, field, asdict
from typing import Callable, List, Optional

import numpy as np

MARK_HZ = 1200.0
SPACE_HZ = 2200.0
BAUD = 1200.0


# ---------------------------------------------------------------------------
# CRC-16/X.25 (AX.25 FCS)
# ---------------------------------------------------------------------------
def _make_crc_table():
    tbl = []
    for i in range(256):
        c = i
        for _ in range(8):
            c = (c >> 1) ^ 0x8408 if c & 1 else c >> 1
        tbl.append(c)
    return tbl


_CRC_TABLE = _make_crc_table()


def crc16_x25(data: bytes) -> int:
    crc = 0xFFFF
    for b in data:
        crc = (crc >> 8) ^ _CRC_TABLE[(crc ^ b) & 0xFF]
    return crc ^ 0xFFFF


# ---------------------------------------------------------------------------
# 小さなDSP部品 (numpyのみ・ストリーミング対応)
# ---------------------------------------------------------------------------
def design_bandpass(fs: float, lo: float, hi: float, taps: int) -> np.ndarray:
    """窓付きsincのFIRバンドパス"""
    n = np.arange(taps) - (taps - 1) / 2.0

    def lp(fc):
        return 2 * fc / fs * np.sinc(2 * fc / fs * n)

    h = (lp(hi) - lp(lo)) * np.blackman(taps)
    # 中心周波数でゲイン1に正規化
    fc = math.sqrt(lo * hi)
    g = abs(np.sum(h * np.exp(-2j * np.pi * fc / fs * np.arange(taps))))
    return h / g


class StreamFIR:
    def __init__(self, h: np.ndarray):
        self.h = h.astype(np.float64)
        self.hist = np.zeros(len(h) - 1)

    def process(self, x: np.ndarray) -> np.ndarray:
        buf = np.concatenate([self.hist, x])
        y = np.convolve(buf, self.h, mode="valid")
        self.hist = buf[-(len(self.h) - 1):]
        return y


class StreamBoxcar:
    """長さNの移動平均(複素数可)"""

    def __init__(self, n: int, dtype=np.complex128):
        self.n = n
        self.hist = np.zeros(n - 1, dtype=dtype)

    def process(self, x: np.ndarray) -> np.ndarray:
        buf = np.concatenate([self.hist, x])
        c = np.cumsum(buf)
        c = np.concatenate([[0], c])
        y = (c[self.n:] - c[:-self.n]) / self.n
        self.hist = buf[-(self.n - 1):]
        return y


# ---------------------------------------------------------------------------
# HDLC / AX.25 フレーム復元 (1デコーダ分)
# ---------------------------------------------------------------------------
class BitSlicer:
    """DPLLでビットを取り出し、NRZI→HDLC→FCS検査まで行う"""

    MIN_FRAME = 18   # dest7 + src7 + ctrl1 + pid1 + fcs2
    MAX_FRAME = 400

    def __init__(self, fs: float, on_frame: Callable[[bytes], None], try_fix: bool = True,
                 baud: float = BAUD, g3ruh: bool = False):
        self.try_fix = try_fix
        self.step = baud / fs
        # v4.12: 9600bps(G3RUH)はNRZIの前に自己同期デスクランブル(x^17+x^12+1)が入る
        self.g3ruh = g3ruh
        self.lfsr = 0
        self.phase = 0.0
        self.prev_sym = False
        self.prev_raw = False
        self.on_frame = on_frame
        # HDLC状態
        self.ones = 0
        self.shift = 0          # 直近8ビット(フラグ検出用)
        self.cur_byte = 0
        self.nbits = 0
        self.frame = bytearray()
        self.in_frame = False
        self.locked_count = 0

    def process(self, syms: List[bool]):
        phase = self.phase
        step = self.step
        prev = self.prev_sym
        for s in syms:
            if s != prev:
                # 遷移点でPLL位相を0側(遷移位置)へ引き込む
                phase *= 0.55 if self.locked_count > 16 else 0.75
                prev = s
            phase += step
            if phase >= 0.5:
                phase -= 1.0
                self._bit(s)
        self.phase = phase
        self.prev_sym = prev

    def _bit(self, raw: bool):
        if self.g3ruh:
            r = 1 if raw else 0
            st = self.lfsr
            raw = bool((r ^ (st >> 16) ^ (st >> 11)) & 1)
            self.lfsr = ((st << 1) | r) & 0x1FFFF
        # NRZI: 変化なし=1, 変化あり=0
        bit = 1 if raw == self.prev_raw else 0
        self.prev_raw = raw

        self.shift = ((self.shift >> 1) | (bit << 7)) & 0xFF
        if self.shift == 0x7E:      # フラグ 01111110
            self._end_frame()
            self.in_frame = True
            self.frame = bytearray()
            self.cur_byte = 0
            self.nbits = 0
            self.ones = 0
            return
        if self.shift == 0xFE or (bit == 1 and self.ones >= 6):
            # 7個以上の連続1 = アボート
            self.in_frame = False
            self.ones = self.ones + 1 if bit else 0
            return

        if not self.in_frame:
            self.ones = self.ones + 1 if bit else 0
            return

        if bit == 1:
            self.ones += 1
        else:
            if self.ones == 5:      # スタッフィングされた0を捨てる
                self.ones = 0
                return
            self.ones = 0

        self.cur_byte |= bit << self.nbits
        self.nbits += 1
        if self.nbits == 8:
            self.frame.append(self.cur_byte)
            self.cur_byte = 0
            self.nbits = 0
            if len(self.frame) > self.MAX_FRAME:
                self.in_frame = False

    def _end_frame(self):
        if not self.in_frame:
            return
        # フラグの最初の7ビット(0111111)がframeに入りかけている分はnbitsに残るだけなので無視
        f = bytes(self.frame)
        if len(f) < self.MIN_FRAME:
            return
        body, fcs = f[:-2], f[-2] | (f[-1] << 8)
        if crc16_x25(body) == fcs:
            self.locked_count = 64
            self.on_frame(body, False)
            return
        # v4.12: CRC不一致でも、単発/隣接2ビットの誤りなら訂正して救う
        if self.try_fix and len(f) >= 30:
            try:
                fixed = try_fix_frame(f)
            except Exception:
                fixed = None
            if fixed is not None:
                self.on_frame(fixed, True)




# ---------------------------------------------------------------------------
# FCS(CRC)を使ったビット誤り訂正 (DireWolf の "fix bits" 相当、単発/隣接2ビットのみ)
#   NRZIでは1シンボルの判定ミスで隣り合う2ビットが反転するため、隣接2ビット訂正が効く。
#   CRCは線形なので「ビットiを反転した時のCRC変化量」を長さごとに前計算し、numpyで一括照合する。
#   誤訂正を防ぐため、訂正後はAX.25として正しい形(コールサイン文字・UIフレーム)かを厳しく確認する。
# ---------------------------------------------------------------------------
_FIX_CACHE = {}


def _crc_deltas(n_bytes: int) -> np.ndarray:
    """長さn_bytes(本体+FCS)のフレームで、各ビットを反転した時の (crc(本体) ^ 受信FCS) の変化量"""
    d = _FIX_CACHE.get(n_bytes)
    if d is not None:
        return d
    body = n_bytes - 2
    zero = bytes(body)
    c0 = crc16_x25(zero)
    out = np.zeros(n_bytes * 8, dtype=np.uint32)
    buf = bytearray(body)
    for k in range(body):
        for b in range(8):
            buf[k] = 1 << b
            out[k * 8 + b] = crc16_x25(bytes(buf)) ^ c0
        buf[k] = 0
    for b in range(16):  # FCS自体のビット反転(下位バイト先)
        out[body * 8 + b] = 1 << b
    if len(_FIX_CACHE) > 64:
        _FIX_CACHE.clear()
    _FIX_CACHE[n_bytes] = out
    return out


def _looks_like_ui(frame: bytes) -> bool:
    """訂正結果の妥当性確認: アドレス部の文字/SSID形式、UI(0x03/0xF0)、情報部が概ね印字可能"""
    r = parse_ax25(frame)
    if r is None:
        return False
    src, dest, path, info = r
    for call in [src, dest] + [p.rstrip("*") for p in path]:
        base = call.split("-")[0]
        if not (1 <= len(base) <= 6) or not all(c.isdigit() or ("A" <= c <= "Z") for c in base):
            return False
    if not info:
        return False
    body = info
    if info[0] in "`'\x1c\x1d":
        # Mic-E: 先頭9文字(経度・速度・シンボル)は 0x1c-0x7f、以降は印字可能文字
        if len(info) < 9 or not all(0x1c <= ord(ch) <= 0x7f for ch in info[:9]):
            return False
        body = info[9:]
    return all(0x20 <= ord(ch) <= 0x7e or ch in "\r\n" for ch in body)


def try_fix_frame(f: bytes):
    """CRC不一致のフレームを単発/隣接2ビット訂正で救う。救えなければNone。"""
    n = len(f)
    if n < 18 or n > 330:
        return None
    syn = crc16_x25(f[:-2]) ^ (f[-2] | (f[-1] << 8))
    if syn == 0:
        return f[:-2]
    d = _crc_deltas(n)
    cands = list(np.nonzero(d == syn)[0])
    pair = np.nonzero((d[:-1] ^ d[1:]) == syn)[0]
    tries = [(int(i),) for i in cands] + [(int(i), int(i) + 1) for i in pair]
    for flips in tries:
        b = bytearray(f)
        for i in flips:
            b[i // 8] ^= 1 << (i % 8)
        body = bytes(b[:-2])
        if crc16_x25(body) == (b[-2] | (b[-1] << 8)) and _looks_like_ui(body):
            return body
    return None

# ---------------------------------------------------------------------------
# 復調器本体
# ---------------------------------------------------------------------------
class AfskDemodulator:
    """
    1本の検波器 + スペースゲイン違いの複数スライサ。
    space_gains: FMのエンファシス不整合によるマーク/スペース振幅差を補正する。
      1.0=フラット, >1=2200Hzが弱い(ディエンファシスあり)場合, <1=強い場合
    """

    def __init__(self, fs: float, on_frame: Callable[[bytes, int], None],
                 space_gains=(1.0, 1.5, 2.0, 3.0, 4.0, 0.6)):
        self.fs = fs
        self.bpf = StreamFIR(design_bandpass(fs, 800, 2600, taps=int(fs / 1200 * 6) | 1))
        spb = max(2, int(round(fs / BAUD)))
        self.lpf_m = StreamBoxcar(spb)
        self.lpf_s = StreamBoxcar(spb)
        self.n = 0
        self.wm = 2 * np.pi * MARK_HZ / fs
        self.ws = 2 * np.pi * SPACE_HZ / fs
        self.gains = space_gains
        self.slicers = [BitSlicer(fs, (lambda f, fixed=False, i=i: on_frame(f, i + (50 if fixed else 0))))
                        for i in range(len(space_gains))]

    def feed(self, x: np.ndarray):
        x = self.bpf.process(x.astype(np.float64))
        t = self.n + np.arange(len(x))
        self.n = (self.n + len(x)) % int(self.fs * 1000)  # 1000秒周期で巻き戻し(1200/2200Hzとも整数周期)
        m = np.abs(self.lpf_m.process(x * np.exp(-1j * self.wm * t)))
        s = np.abs(self.lpf_s.process(x * np.exp(-1j * self.ws * t)))
        for g, sl in zip(self.gains, self.slicers):
            sl.process(((m - g * s) > 0).tolist())



class DualDemodulator:
    """通常の復調器に加え、プリエンファシス(y[n]=x[n]-a*x[n-1])をかけた信号用の復調器を並走させる。
    リグのディエンファシスで波形自体が歪んだ(2200Hz側が弱く鈍った)パケットを拾うため。
    実受信(144.66MHz, 7L1MJH-1)で、通常経路では取れずプリエンファシス経路で取れた例あり。
    on_frame(frame, idx): idx は通常経路 0..N-1、プリエンファシス経路は 100+。"""

    def _arb(self, frame: bytes, idx: int):
        """訂正フレーム(idx%100>=50)は保留し、前後0.1秒の間にCRC一致フレームが無ければ採用する"""
        if (idx % 100) >= 50:
            self.pending.append((frame, idx))
        else:
            self.exact_seen = True
            self.out(frame, idx)

    def __init__(self, fs: float, on_frame, preemph: float = 0.95):
        self.out = on_frame
        self.pending = []
        self.prev_pending = []
        self.exact_seen = False
        self.exact_prev = False
        on_frame = self._arb
        # a=0.95・スライサ6段: 実受信の録音3件(JH1WUX-1, 7L1MJH-1 x2)をすべて復号できた組み合わせ
        self.a = preemph
        self.prev = 0.0
        self.d0 = AfskDemodulator(fs, on_frame)
        self.d1 = AfskDemodulator(fs, lambda f, i: on_frame(f, 100 + i),
                                  space_gains=(1.0, 0.7, 1.4, 1.6, 2.0, 2.8))

    def feed(self, x: np.ndarray):
        x = np.asarray(x, dtype=np.float64)
        self._feed(x)
        # 1つ前のチャンクで保留した訂正フレームは、前・今・次のチャンクにCRC一致フレームが無ければ出す
        if self.prev_pending and not (self.exact_prev or self.exact_seen):
            seen = set()
            for f, i in self.prev_pending:
                if f not in seen:
                    seen.add(f)
                    self.out(f, i)
        self.prev_pending = self.pending if not self.exact_seen else []
        self.exact_prev = self.exact_seen
        self.pending = []
        self.exact_seen = False

    def _feed(self, x: np.ndarray):
        self.d0.feed(x)
        if len(x):
            y = np.empty_like(x)
            y[0] = x[0] - self.a * self.prev
            y[1:] = x[1:] - self.a * x[:-1]
            self.prev = float(x[-1])
            self.d1.feed(y * 2.0)

class G3ruhDemodulator:
    """v4.12: 9600bps (G3RUH/K9NG, FSK直接変調) の復調器。
    音声はベースバンド(スクランブル済みNRZI)なので、DC除去→ローパス→レベル正規化→
    しきい値違いの複数スライサ→DPLL→デスクランブル→NRZI→HDLC の順に処理する。
    サンプルレートは 38400Hz 以上(推奨 48000Hz)が必要。リグ側はフラット(9600用)の
    データ端子/USB音声出力を使うこと(1200用のディエンファシス音声では復号できない)。
    on_frame(frame, idx): idx は 200 + スライサ番号。"""

    BAUD96 = 9600.0

    def __init__(self, fs: float, on_frame, thresholds=(0.0, 0.12, -0.12, 0.25, -0.25)):
        self.fs = fs
        taps = int(fs / self.BAUD96 * 8) | 1
        n = np.arange(taps) - (taps - 1) / 2.0
        fc = self.BAUD96 * 0.6
        h = 2 * fc / fs * np.sinc(2 * fc / fs * n) * np.blackman(taps)
        self.lpf = StreamFIR(h / np.sum(h))
        self.dcf = StreamBoxcar(max(8, int(fs * 0.02)), dtype=np.float64)
        self.rms_a = math.exp(-1.0 / (fs * 0.05))        # 約50msのレベル追従
        self.ms = 1e-6
        self.th = thresholds
        self.slicers = [BitSlicer(fs, (lambda f, fixed=False, i=i: on_frame(f, 200 + i)),
                                  try_fix=False, baud=self.BAUD96, g3ruh=True)
                        for i in range(len(thresholds))]

    def feed(self, x: np.ndarray):
        x = np.asarray(x, dtype=np.float64)
        if not len(x):
            return
        # DC除去: 直近約20msの平均を引く(ベクトル演算。スクランブル済み9600bpsはDC成分が小さい)
        y = x - self.dcf.process(x)
        y = self.lpf.process(y)
        # レベル正規化(ブロック内一定のRMSで割る)
        ms = self.ms
        blk = float(np.mean(y * y)) if len(y) else 0.0
        ra = self.rms_a ** len(y)
        ms = ra * ms + (1 - ra) * blk
        self.ms = max(ms, 1e-9)
        z = y / math.sqrt(self.ms)
        for t, sl in zip(self.th, self.slicers):
            sl.process((z > t).tolist())


# ---------------------------------------------------------------------------
# AX.25 / APRS 解析
# ---------------------------------------------------------------------------
@dataclass
class AprsPacket:
    src: str
    dest: str
    path: List[str]
    info: str
    raw: str                         # TNC2形式 SRC>DEST,PATH:info
    rx_time: float = field(default_factory=time.time)
    type: str = "unknown"            # position / mic-e / object / item / status / message / ...
    lat: Optional[float] = None
    lon: Optional[float] = None
    symbol_table: Optional[str] = None
    symbol: Optional[str] = None
    course: Optional[int] = None     # 度
    speed_kmh: Optional[float] = None
    altitude_m: Optional[float] = None
    comment: str = ""
    name: Optional[str] = None       # object/item名
    addressee: Optional[str] = None  # message宛先
    message: Optional[str] = None
    mic_e_status: Optional[str] = None
    decoder: int = 0                 # どのスライサで取れたか(調整用)

    def to_dict(self):
        return asdict(self)


def _decode_addr(b: bytes):
    call = "".join(chr(c >> 1) for c in b[:6]).strip()
    ssid = (b[6] >> 1) & 0x0F
    h = bool(b[6] & 0x80)
    last = bool(b[6] & 0x01)
    return (f"{call}-{ssid}" if ssid else call), h, last


def parse_ax25(frame: bytes):
    """戻り値: (src, dest, path[list], info_str) / UIフレーム以外はNone"""
    addrs = []
    i = 0
    while True:
        if i + 7 > len(frame):
            return None
        a, h, last = _decode_addr(frame[i:i + 7])
        addrs.append((a, h))
        i += 7
        if last or len(addrs) >= 10:
            break
    if len(addrs) < 2 or i + 2 > len(frame):
        return None
    ctrl, pid = frame[i], frame[i + 1]
    if ctrl != 0x03 or pid != 0xF0:
        return None
    dest = addrs[0][0]
    src = addrs[1][0]
    path = [a + ("*" if h else "") for a, h in addrs[2:]]
    info = frame[i + 2:].decode("latin-1")
    return src, dest, path, info


def _b91(s: str) -> int:
    v = 0
    for c in s:
        v = v * 91 + (ord(c) - 33)
    return v


def _parse_uncompressed(s: str):
    """'DDMM.mmN/DDDMM.mmE>' (19文字) → lat, lon, table, sym, rest"""
    if len(s) < 19:
        return None
    lat_s, table, lon_s, sym = s[0:8], s[8], s[9:18], s[18]
    lat_s = lat_s.replace(" ", "0")
    lon_s = lon_s.replace(" ", "0")
    try:
        lat = int(lat_s[0:2]) + float(lat_s[2:7]) / 60.0
        lon = int(lon_s[0:3]) + float(lon_s[3:8]) / 60.0
    except ValueError:
        return None
    if lat_s[7] in "Ss":
        lat = -lat
    elif lat_s[7] not in "Nn":
        return None
    if lon_s[8] in "Ww":
        lon = -lon
    elif lon_s[8] not in "Ee":
        return None
    return lat, lon, table, sym, s[19:]


def _parse_compressed(s: str):
    """'/YYYYXXXX$csT' (13文字)"""
    if len(s) < 13:
        return None
    table = s[0]
    try:
        lat = 90.0 - _b91(s[1:5]) / 380926.0
        lon = -180.0 + _b91(s[5:9]) / 190463.0
    except Exception:
        return None
    sym = s[9]
    c, sp, t = s[10], s[11], s[12]
    course = speed = alt = None
    if c != " ":
        ctype = (ord(t) - 33) >> 3 & 0x03
        if ctype == 2:  # GGA由来 → 高度
            alt = (1.002 ** _b91(c + sp)) * 0.3048
        elif "!" <= c <= "z":
            course = (ord(c) - 33) * 4
            speed = (1.08 ** (ord(sp) - 33) - 1) * 1.852
    return lat, lon, table, sym, course, speed, alt, s[13:]


def _apply_ext(p: AprsPacket, rest: str):
    """コメント先頭の CSE/SPD と /A=xxxxxx"""
    if len(rest) >= 7 and rest[3] == "/" and rest[:3].isdigit() and rest[4:7].isdigit():
        p.course = int(rest[:3]) or None
        p.speed_kmh = int(rest[4:7]) * 1.852
        rest = rest[7:]
    k = rest.find("/A=")
    if k >= 0 and len(rest) >= k + 9:
        try:
            p.altitude_m = int(rest[k + 3:k + 9]) * 0.3048
            rest = rest[:k] + rest[k + 9:]
        except ValueError:
            pass
    p.comment = rest.strip()


def _parse_position_body(p: AprsPacket, body: str):
    if not body:
        return
    if body[0] in "/\\ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghij" and len(body) >= 13 and not body[1].isdigit():
        r = _parse_compressed(body)
        if r:
            p.lat, p.lon, p.symbol_table, p.symbol, p.course, p.speed_kmh, p.altitude_m, rest = r
            _apply_ext(p, rest)
            return
    r = _parse_uncompressed(body)
    if r:
        p.lat, p.lon, p.symbol_table, p.symbol, rest = r
        _apply_ext(p, rest)


_MICE_MSG = {7: "Off Duty", 6: "En Route", 5: "In Service", 4: "Returning",
             3: "Committed", 2: "Special", 1: "Priority", 0: "Emergency"}


def _parse_mic_e(p: AprsPacket, dest: str, info: str):
    d = dest.split("-")[0]
    if len(d) < 6 or len(info) < 9:
        return
    digits = []
    msg_bits = []
    custom = False
    for c in d[:6]:
        if "0" <= c <= "9":
            digits.append(ord(c) - 48); msg_bits.append(0)
        elif "A" <= c <= "J":
            digits.append(ord(c) - 65); msg_bits.append(1); custom = True
        elif "P" <= c <= "Y":
            digits.append(ord(c) - 80); msg_bits.append(1)
        elif c in "KLZ":
            digits.append(0); msg_bits.append(0 if c == "L" else 1)
            if c == "K":
                custom = True
        else:
            return
    lat = digits[0] * 10 + digits[1] + (digits[2] * 10 + digits[3] + (digits[4] * 10 + digits[5]) / 100.0) / 60.0
    north = "P" <= d[3] <= "Z"
    lon_off = "P" <= d[4] <= "Z"
    west = "P" <= d[5] <= "Z"
    if not north:
        lat = -lat

    b = [ord(c) - 28 for c in info[1:8]]
    deg = b[0] + (100 if lon_off else 0)
    if 180 <= deg <= 189:
        deg -= 80
    elif 190 <= deg <= 199:
        deg -= 190
    mins = b[1] - 60 if b[1] >= 60 else b[1]
    lon = deg + (mins + b[2] / 100.0) / 60.0
    if west:
        lon = -lon

    speed = b[3] * 10 + b[4] // 10
    course = (b[4] % 10) * 100 + b[5]
    if speed >= 800:
        speed -= 800
    if course >= 400:
        course -= 400

    p.lat, p.lon = lat, lon
    p.speed_kmh = speed * 1.852
    p.course = course or None
    p.symbol = info[7]
    p.symbol_table = info[8]
    v = msg_bits[0] * 4 + msg_bits[1] * 2 + msg_bits[2]
    p.mic_e_status = ("Custom-%d" % v) if custom else _MICE_MSG[v]
    rest = info[9:]
    # 高度: "xxx}" (base91, 基準-10000m)
    k = rest.find("}")
    if k >= 3:
        try:
            p.altitude_m = _b91(rest[k - 3:k]) - 10000
            rest = rest[:k - 3] + rest[k + 1:]
        except Exception:
            pass
    # 先頭の機種識別子(>, ], バッククォート, シングルクォート)を1文字だけ除去
    if rest[:1] in (">", "]", "`", "'"):
        rest = rest[1:]
    p.comment = rest.strip()


def parse_aprs(src: str, dest: str, path: List[str], info: str) -> AprsPacket:
    raw = f"{src}>{dest}" + ("," + ",".join(path) if path else "") + ":" + info
    p = AprsPacket(src=src, dest=dest, path=path, info=info, raw=raw)
    if not info:
        return p
    t = info[0]
    try:
        if t in "!=":
            p.type = "position"
            _parse_position_body(p, info[1:])
        elif t in "/@":
            p.type = "position"
            _parse_position_body(p, info[8:])
        elif t in "`'\x1c\x1d":
            p.type = "mic-e"
            _parse_mic_e(p, dest, info)
        elif t == ";" and len(info) >= 18:
            p.type = "object"
            p.name = info[1:10].strip()
            _parse_position_body(p, info[18:])
        elif t == ")":
            p.type = "item"
            k = min([i for i in (info.find("!", 1), info.find("_", 1)) if i > 0] or [-1])
            if k > 0:
                p.name = info[1:k].strip()
                _parse_position_body(p, info[k + 1:])
        elif t == ">":
            p.type = "status"
            p.comment = info[1:].strip()
        elif t == ":" and len(info) >= 11 and info[10] == ":":
            p.type = "message"
            p.addressee = info[1:10].strip()
            p.message = info[11:]
        elif t == "}":
            p.type = "third-party"
            p.comment = info[1:]
        else:
            # データ型文字の後ろ(40文字以内)に'!'がある古い形式
            k = info.find("!")
            if 0 < k <= 40:
                p.type = "position"
                _parse_position_body(p, info[k + 1:])
    except Exception:
        pass
    return p


# ---------------------------------------------------------------------------
# 外向けのデコーダ
# ---------------------------------------------------------------------------
class AprsDecoder:
    """
    dec = AprsDecoder(16000, on_packet=lambda pkt: print(pkt.raw))
    dec.feed(int16_array)
    複数スライサで同じフレームが取れた場合は dedup_sec 以内の重複を捨てる。
    """

    def __init__(self, sample_rate: int = 16000,
                 on_packet: Optional[Callable[[AprsPacket], None]] = None,
                 space_gains=(1.0, 1.5, 2.0, 3.0, 4.0, 0.6), dedup_sec: float = 1.0,
                 baud: int = 1200):
        self.on_packet = on_packet or (lambda p: None)
        self.dedup_sec = dedup_sec
        self._recent = {}
        self.stats = {"frames": 0, "packets": 0, "by_decoder": {}}
        if baud == 9600:
            self.demod = G3ruhDemodulator(sample_rate, self._on_frame)
        else:
            self.demod = DualDemodulator(sample_rate, self._on_frame)
            self.demod.d0 = AfskDemodulator(sample_rate, self.demod._arb, space_gains)

    def feed(self, samples: np.ndarray):
        if samples.dtype == np.int16:
            samples = samples.astype(np.float64) / 32768.0
        self.demod.feed(samples)

    def _on_frame(self, frame: bytes, decoder_idx: int):
        self.stats["frames"] += 1
        now = time.monotonic()
        last = self._recent.get(frame)
        if last is not None and now - last < self.dedup_sec:
            return
        self._recent[frame] = now
        if len(self._recent) > 256:
            self._recent = {k: v for k, v in self._recent.items() if now - v < self.dedup_sec}
        r = parse_ax25(frame)
        if r is None:
            return
        pkt = parse_aprs(*r)
        pkt.decoder = decoder_idx
        self.stats["packets"] += 1
        self.stats["by_decoder"][decoder_idx] = self.stats["by_decoder"].get(decoder_idx, 0) + 1
        self.on_packet(pkt)


def distance_bearing(lat1, lon1, lat2, lon2):
    """自局(lat1,lon1)から相手(lat2,lon2)への距離km・方位度"""
    R = 6371.0
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dl = math.radians(lon2 - lon1)
    a = math.sin((p2 - p1) / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    dist = 2 * R * math.asin(min(1.0, math.sqrt(a)))
    y = math.sin(dl) * math.cos(p2)
    x = math.cos(p1) * math.sin(p2) - math.sin(p1) * math.cos(p2) * math.cos(dl)
    brg = (math.degrees(math.atan2(y, x)) + 360) % 360
    return dist, brg



# ---------------------------------------------------------------------------
# 診断用: 受信バースト検出 (FMのクワイエティング=信号でノイズが静まる/無音から音が出る)
#   復号できなかったバーストを /tmp/aprs_miss_HHMMSS.wav に残し(最新10個)、
#   ログに "burst 0.9s decoded=N" を出す。取りこぼし率の確認と原因解析に使う。
# ---------------------------------------------------------------------------
class BurstWatcher:
    def __init__(self, fs: int, outdir: str = "/tmp", keep: int = 10):
        from collections import deque
        self.fs = fs
        self.win = int(fs * 0.05)
        self.pend = np.zeros(0)
        self.hp_hist = deque(maxlen=200)    # 待機中の高域ノイズ電力(dB)の履歴(約10秒)
        self.rms_hist = deque(maxlen=200)
        self.audio = deque()                # 直近6秒の生音声(int16)
        self.audio_n = 0
        self.audio_max = fs * 6
        self.in_burst = False
        self.cnt_on = 0
        self.cnt_off = 0
        self.start = 0
        self.end = 0
        self.frames = 0
        self.eval_at = None
        self.t = 0                          # 受け取った総サンプル数
        self.outdir = outdir
        self.keep = keep
        f = np.fft.rfftfreq(self.win, 1.0 / fs)
        self.hp_mask = (f >= 2800) & (f <= 3400)
        self.han = np.hanning(self.win)

    def note_frame(self):
        if self.in_burst or self.eval_at is not None:
            self.frames += 1

    def feed(self, a16: np.ndarray):
        self.audio.append(a16.copy())
        self.audio_n += len(a16)
        while self.audio_n - len(self.audio[0]) > self.audio_max:
            self.audio_n -= len(self.audio.popleft())
        x = np.concatenate([self.pend, a16.astype(np.float64) / 32768.0])
        i = 0
        while i + self.win <= len(x):
            w = x[i:i + self.win]
            i += self.win
            self.t += self.win
            self._window(w)
        self.pend = x[i:]

    def _window(self, w):
        S = np.abs(np.fft.rfft(w * self.han)) ** 2
        hp = 10 * math.log10(float(np.mean(S[self.hp_mask])) + 1e-20)
        rms = 10 * math.log10(float(np.mean(w * w)) + 1e-20)
        quiet = False
        if len(self.hp_hist) >= 40:
            base_hp = float(np.median(self.hp_hist))
            base_rms = float(np.median(self.rms_hist))
            if base_rms > -55:      # スケルチ開(ノイズあり): ノイズが静まったら信号
                quiet = hp < base_hp - 10
            else:                   # スケルチ閉(無音): 音が出たら信号
                quiet = rms > base_rms + 15
        if not self.in_burst:
            if quiet:
                self.cnt_on += 1
                if self.cnt_on >= 2:
                    self.in_burst = True
                    self.start = self.t - 2 * self.win
                    self.frames = 0
                    self.cnt_off = 0
            else:
                self.cnt_on = 0
                self.hp_hist.append(hp)
                self.rms_hist.append(rms)
        else:
            if quiet:
                self.cnt_off = 0
            else:
                self.cnt_off += 1
                if self.cnt_off >= 3:
                    self.in_burst = False
                    self.cnt_on = 0
                    self.end = self.t - 3 * self.win
                    if (self.end - self.start) >= 0.25 * self.fs:
                        self.eval_at = self.t + int(0.6 * self.fs)
        if self.eval_at is not None and self.t >= self.eval_at and not self.in_burst:
            self._evaluate()

    def _evaluate(self):
        self.eval_at = None
        dur = (self.end - self.start) / self.fs
        # バースト中の音量。受信音がほぼ無音(-30dBFS未満)なら、自局送信中に受信音声が
        # ミュートされた区間(FTX-1内蔵モデムのビーコン送信など)であり、取りこぼしではない。
        lvl = -120.0
        try:
            allpcm0 = np.concatenate(list(self.audio)).astype(np.float64) / 32768.0
            first0 = self.t - len(allpcm0)
            seg = allpcm0[max(0, self.start - first0):max(0, self.end - first0)]
            if len(seg):
                lvl = 20 * math.log10(math.sqrt(float(np.mean(seg * seg))) + 1e-9)
        except Exception:
            pass
        if self.frames == 0 and lvl < -30:
            print(f"[aprsrx] burst {dur:.2f}s level={lvl:.0f}dBFS -> muted (own TX?)", flush=True)
            return
        print(f"[aprsrx] burst {dur:.2f}s level={lvl:.0f}dBFS decoded={self.frames}", flush=True)
        if self.frames == 0:
            try:
                import wave, glob, os
                allpcm = np.concatenate(list(self.audio))
                first = self.t - len(allpcm)  # allpcm[0] の通しサンプル位置(概算)
                a = max(0, self.start - int(1.5 * self.fs) - first)
                b = min(len(allpcm), self.end + int(0.3 * self.fs) - first)
                if b > a:
                    fn = os.path.join(self.outdir, time.strftime("aprs_miss_%H%M%S.wav"))
                    with wave.open(fn, "wb") as wf:
                        wf.setnchannels(1)
                        wf.setsampwidth(2)
                        wf.setframerate(self.fs)
                        wf.writeframes(allpcm[a:b].astype(np.int16).tobytes())
                    old = sorted(glob.glob(os.path.join(self.outdir, "aprs_miss_*.wav")))
                    for o in old[:-self.keep]:
                        os.remove(o)
                    print(f"[aprsrx] saved undecoded burst {fn}", flush=True)
            except Exception as e:
                print(f"[aprsrx] miss save failed: {e}", flush=True)

# ---------------------------------------------------------------------------
# KISSサーバモード (DireWolfのKISSPORT互換・受信専用)
#   arecordでALSAから直接取り込み、復号したAX.25フレームをKISSでTCPクライアントへ配る。
#   api.py の _aprs_rx_loop は DireWolf と区別なくこのポートに接続できる。
# ---------------------------------------------------------------------------
def kiss_escape(frame: bytes) -> bytes:
    return frame.replace(b"\xdb", b"\xdb\xdd").replace(b"\xc0", b"\xdb\xdc")


def _set_pdeathsig():
    """親(このデコーダ)がSIGKILLで落ちてもarecordが残ってALSAを掴み続けないようにする"""
    try:
        import ctypes, signal as _sig
        ctypes.CDLL("libc.so.6", use_errno=True).prctl(1, _sig.SIGKILL)  # PR_SET_PDEATHSIG
    except Exception:
        pass


def run_kiss_server(device: str, rate: int, port: int, host: str = "127.0.0.1",
                    use_stdin: bool = False, baud: int = 1200):
    import socket
    import subprocess
    import threading
    import signal as _sig

    clients = []
    lock = threading.Lock()

    def on_packet_frame(frame: bytes, idx: int):
        pkt = b"\xc0\x00" + kiss_escape(frame) + b"\xc0"
        with lock:
            for c in list(clients):
                try:
                    c.sendall(pkt)
                except Exception:
                    clients.remove(c)
                    try:
                        c.close()
                    except Exception:
                        pass

    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind((host, port))
    srv.listen(4)

    def acceptor():
        while True:
            c, _ = srv.accept()
            c.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
            with lock:
                clients.append(c)
            # 受信専用なのでクライアントからのKISS(送信要求)は読み捨てる
            threading.Thread(target=_drain, args=(c,), daemon=True).start()

    def _drain(c):
        try:
            while c.recv(1024):
                pass
        except Exception:
            pass

    threading.Thread(target=acceptor, daemon=True).start()

    # 重複除去付きでフレームを流す(複数スライサで同じフレームが取れるため)
    recent = {}

    def on_frame(frame: bytes, idx: int):
        now = time.monotonic()
        if now - recent.get(frame, -99) < 1.0:
            return
        recent[frame] = now
        if len(recent) > 128:
            for k in [k for k, v in recent.items() if now - v > 1.0]:
                recent.pop(k, None)
        on_packet_frame(frame, idx)
        bw.note_frame()
        print(f"[aprsrx] frame {len(frame)}B slicer={idx}", flush=True)

    bw = BurstWatcher(rate)
    # v4.20: デバイスから取り込むときはステレオで取り、左右を別々に復号する。
    #   FTX-1等のMain/Sub機はUSB音声の左右にMain/Subを分けて出す。従来の「-c 1」取込はALSAが
    #   左右を平均してしまい、M/S(デュアル表示)でSubが別周波数だとSub側の雑音が混ざって
    #   Main側のビーコンが復号できなかった(Mainシングルなら復号できていた)。
    #   どちらの側にAPRSを出していても受かるよう、両チャンネルを復号する(同一フレームは1秒以内なら1回だけ)。
    channels = 1 if use_stdin else 2

    def _make_demod():
        if baud == 9600:
            if rate < 38400:
                print(f"[aprsrx] WARNING: 9600bps needs >=38400Hz sampling (rate={rate})", flush=True)
            return G3ruhDemodulator(rate, on_frame)
        return DualDemodulator(rate, on_frame)
    demods = [_make_demod() for _ in range(channels)]
    if use_stdin:
        # 音声配信中: api.py(_FfmpegMgr)が配信中のPCMを標準入力へ流してくる。
        #   取込デバイスを奪い合わずに、配信中も受信デコードを続けるためのモード。
        class _StdinSrc:
            stdout = sys.stdin.buffer

            def kill(self):
                pass
        proc = _StdinSrc()
        device = "stdin"
    else:
        # exec -a で名前を付け、api.py側から pkill -f aprsrx_arecord で確実に止められるようにする
        cmd = ["bash", "-c", f'exec -a aprsrx_arecord arecord -q -D "$0" -f S16_LE -r {rate} -c {channels} -t raw',
               device]
        proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, preexec_fn=_set_pdeathsig)

    def _term(*_):
        try:
            proc.kill()
        except Exception:
            pass
        sys.exit(0)

    _sig.signal(_sig.SIGTERM, _term)
    _sig.signal(_sig.SIGINT, _term)

    # 診断用: 直近30秒の音声を保持し、SIGUSR1 で /tmp/aprs_dump.wav に書き出す
    #   (kill -USR1 $(pgrep -f aprs_afsk1200.py) )。10秒ごとに入力レベルもログに出す。
    from collections import deque
    ring = deque()  # 直近30秒分(バイト数で管理。届く塊の大きさは一定でないため)
    ring_bytes = [0]
    ring_max = rate * 2 * channels * 30
    stat = {"t": time.monotonic(), "sq": [0.0] * channels, "n": 0, "pk": [0] * channels}

    def _dump(*_):
        try:
            import wave
            with wave.open("/tmp/aprs_dump.wav", "wb") as w:
                w.setnchannels(channels)
                w.setsampwidth(2)
                w.setframerate(rate)
                w.writeframes(b"".join(ring))
            print("[aprsrx] dumped /tmp/aprs_dump.wav", flush=True)
        except Exception as e:
            print(f"[aprsrx] dump failed: {e}", flush=True)

    _sig.signal(_sig.SIGUSR1, _dump)
    print(f"[aprsrx] listening KISS {host}:{port} device={device} rate={rate} baud={baud}", flush=True)
    chunk = rate // 10 * 2 * channels
    frame_bytes = 2 * channels
    pending = b""
    import select as _select
    import os as _os
    fd = proc.stdout.fileno()
    got_any = False
    while True:
        r, _, _ = _select.select([fd], [], [], 1.0)
        if not r:
            now = time.monotonic()
            if now - stat["t"] >= 10:
                print("[aprsrx] no audio input for 10s", flush=True)
                stat.update(t=now, sq=[0.0] * channels, n=0, pk=[0] * channels)
            continue
        b = _os.read(fd, chunk)
        if not b:
            print("[aprsrx] capture ended (device busy or removed)", flush=True)
            break
        if not got_any:
            got_any = True
            print(f"[aprsrx] audio input started ({len(b)} bytes, {channels}ch)", flush=True)
        b = pending + b
        cut = len(b) // frame_bytes * frame_bytes
        b, pending = b[:cut], b[cut:]
        if not b:
            continue
        ring.append(b)
        ring_bytes[0] += len(b)
        while ring_bytes[0] > ring_max and ring:
            ring_bytes[0] -= len(ring.popleft())
        a16 = np.frombuffer(b, dtype=np.int16).reshape(-1, channels)
        if len(a16):
            stat["n"] += len(a16)
            for c in range(channels):
                col = a16[:, c].astype(np.float64)
                stat["sq"][c] += float(np.sum(col ** 2))
                stat["pk"][c] = max(stat["pk"][c], int(np.max(np.abs(a16[:, c].astype(np.int32)))))
        now = time.monotonic()
        if now - stat["t"] >= 10 and stat["n"]:
            parts = []
            for c in range(channels):
                rms = math.sqrt(stat["sq"][c] / stat["n"])
                db = 20 * math.log10(rms / 32768) if rms > 0 else -120.0
                pk = 20 * math.log10(stat["pk"][c] / 32768) if stat["pk"][c] > 0 else -120.0
                parts.append(f"{'LR'[c] if channels == 2 else ''}rms={db:.1f}dBFS peak={pk:.1f}dBFS")
            print("[aprsrx] level " + " / ".join(parts), flush=True)
            stat.update(t=now, sq=[0.0] * channels, n=0, pk=[0] * channels)
        for c in range(channels):
            demods[c].feed(a16[:, c].astype(np.float64) / 32768.0)
        try:
            # バースト検出は左右の大きい方で見る
            bw.feed(np.where(np.abs(a16[:, 0].astype(np.int32)) >= np.abs(a16[:, 1].astype(np.int32)), a16[:, 0], a16[:, 1]) if channels == 2 else a16[:, 0])
        except Exception as e:
            print(f"[aprsrx] burst watch error: {e}", flush=True)
    _term()


# ---------------------------------------------------------------------------
# CLI
# ---------------------------------------------------------------------------
def _main():
    import argparse
    ap = argparse.ArgumentParser(description="APRS AFSK1200 / G3RUH9600 decoder (no DireWolf)")
    ap.add_argument("--rate", type=int, default=16000, help="raw入力時のサンプルレート")
    ap.add_argument("--wav", help="WAVファイルを読む(モノラル16bit)")
    ap.add_argument("--tnc2", action="store_true", help="JSONではなくTNC2形式で出力")
    ap.add_argument("--kiss-port", type=int, help="KISSサーバモード(DireWolf互換・受信専用)")
    ap.add_argument("--device", default="plughw:CARD=CODEC,DEV=0", help="KISSモードのALSA取込デバイス")
    ap.add_argument("--stdin", action="store_true", help="KISSモードで標準入力のPCM(S16LE mono)を復号する")
    ap.add_argument("--baud", type=int, default=1200, choices=(1200, 9600),
                    help="1200=AFSK(Bell202) / 9600=G3RUH(推奨 --rate 48000)")
    a = ap.parse_args()

    if a.kiss_port:
        run_kiss_server(a.device, a.rate, a.kiss_port, use_stdin=a.stdin, baud=a.baud)
        return

    def out(p: AprsPacket):
        if a.tnc2:
            print(p.raw, flush=True)
        else:
            print(json.dumps(p.to_dict(), ensure_ascii=False), flush=True)

    if a.wav:
        import wave
        with wave.open(a.wav, "rb") as w:
            fs = w.getframerate()
            ch = w.getnchannels()
            data = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16)
            if ch > 1:
                data = data[::ch]
        dec = AprsDecoder(fs, out, baud=a.baud)
        for i in range(0, len(data), fs // 10):
            dec.feed(data[i:i + fs // 10])
        print(json.dumps(dec.stats), file=sys.stderr)
        return

    dec = AprsDecoder(a.rate, out, baud=a.baud)
    chunk = a.rate // 10 * 2
    stdin = sys.stdin.buffer
    while True:
        b = stdin.read(chunk)
        if not b:
            break
        dec.feed(np.frombuffer(b[: len(b) // 2 * 2], dtype=np.int16))


if __name__ == "__main__":
    _main()
'''


def _start_aprs_rx_thread_if_needed():
    global aprs_rx_running, aprs_rx_thread
    if not (aprs_rx_thread and aprs_rx_thread.is_alive()):
        aprs_rx_running = True
        aprs_rx_thread = threading.Thread(target=_aprs_rx_loop, daemon=True)
        aprs_rx_thread.start()
    else:
        aprs_rx_running = True


def _autostart_aprs_rx():
    """v4.12: FastAPI起動時から受信監視(KISSクライアント)を動かす。
    以前は /aprs_config が届くまで起動せず、Pi再起動/Update Pi 後に設定が送り直されないと、
    デコーダ(自作/direwolf)が復号しても受信一覧に載らなかった。8001に何も居なければ
    2秒ごとに再接続を試みるだけなので、APRSを使わない時も負荷はほぼ無い。"""
    time.sleep(5)
    if aprs_cfg is not None and not aprs_cfg.enabled:
        return
    if aprs_rx_decoder == "off":
        return
    _start_aprs_rx_thread_if_needed()


threading.Thread(target=_autostart_aprs_rx, daemon=True).start()


def _wait_direwolf_kiss_ready(timeout: float = 15.0, port: int = 0) -> bool:
    """KISS ポート (8001) が LISTEN になるまで最大 timeout 秒待つ (Pi Zero は Hamlib 初期化で ~10s かかる)"""
    deadline = time.time() + timeout
    while time.time() < deadline:
        try:
            s = socket.socket()
            s.settimeout(0.5)
            s.connect((KISS_HOST, port or KISS_PORT))
            s.close()
            return True
        except OSError:
            time.sleep(0.3)
    return False


def send_kiss(frame: bytes):
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    s.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
    s.connect((KISS_HOST, KISS_PORT))
    s.sendall(frame)
    s.close()


def aprs_lat(lat):
    deg = int(lat)
    return f"{deg:02d}{(lat - deg) * 60:05.2f}N"


def aprs_lon(lon):
    deg = int(lon)
    return f"{deg:03d}{(lon - deg) * 60:05.2f}E"


def wait_tx_complete(timeout=5.0):
    global tx_started, tx_done
    tx_started = False
    tx_done = False
    start = time.time()
    while time.time() - start < timeout:
        if tx_started:
            break
        time.sleep(0.05)
    if not tx_started:
        return False
    while time.time() - start < timeout:
        if tx_done:
            return True
        time.sleep(0.05)
    return False


def watch_direwolf_tx():
    global tx_watch_running, tx_started, tx_done
    tx_watch_running = True
    proc = subprocess.Popen(
        ["journalctl", "-u", "direwolf", "-f", "-n", "0"],
        stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True
    )
    for line in proc.stdout:
        if not tx_watch_running:
            break
        lu = line.upper()
        if any(k in lu for k in ("PTT ON", "PTT KEY", "TRANSMIT", "SENDING PACKET", "AUDIO: TRANSMIT", "CHANNEL 0")):
            tx_started = True
        if any(k in lu for k in ("PTT OFF", "TX COMPLETE", "AUDIO: PTT OFF")):
            tx_done = True


def aprs_loop():
    global aprs_running, tx_in_progress, aprs_last_heartbeat, normal_freq, last_user_freq_change
    try:
        while aprs_running:
            if tx_in_progress:
                time.sleep(0.1)
                continue
            # Don't start APRS TX while radio is keyed by CW TX or voice PTT
            if radio_cache.get("tx", False):
                time.sleep(0.5)
                continue
            loop_start = time.time()
            if time.time() - aprs_last_heartbeat > 15:
                aprs_running = False
                break
            if rig_vfo_mode == "mainsub":
                # v4.20: Main/Sub機は表示中(操作中)の側を読む("f"は常にMainを返すため)
                with rig_lock:
                    _rf = _rig_get_vfo_freq("FB" if rig_cycle_idx == 2 else "FA")
                cur = str(_rf) if _rf is not None else ""
            else:
                cur = rigctl_cmd_priority("f")
            try:
                read_freq = int(cur.split()[0])
                aprs_freq_hz = int(aprs_freq * 1_000_000)
                if abs(read_freq - aprs_freq_hz) > 100:
                    normal_freq = read_freq  # save home freq before switching to APRS
                if normal_freq is None:
                    normal_freq = 0  # already on APRS freq at start: no home freq to restore
            except Exception:
                time.sleep(1)
                continue
            if rig_vfo_mode == "mainsub":
                # v4.20: 操作中の側がFM系でなければFMにしてから送る(以前は黙って送信を見送っていた)
                _rig_ensure_fm("1" if rig_cycle_idx == 2 else "0")
                mode = "FM"
            else:
                try:
                    mode_raw = rigctl_cmd("m")
                    mode = mode_raw.split()[0].upper() if mode_raw else ""
                except Exception:
                    mode = ""
            if "FM" not in mode:
                time.sleep(1)
                continue
            if aprs_use_gps and (latest_gps["lat"] != 0.0 or latest_gps["lon"] != 0.0):
                lat = latest_gps["lat"]
                lon = latest_gps["lon"]
            else:
                lat = aprs_manual_lat
                lon = aprs_manual_lon
            print(f"[APRS] TX lat={lat:.5f} lon={lon:.5f} (gps={aprs_use_gps} latest={latest_gps})")
            tx_in_progress = True
            # ★ poll_rig/poll_signal は radio_cache["tx"] を見てポーリング負荷を下げる仕組みが
            #   既に音声PTTにはあるが、APRS送信では今まで立てていなかった。そのため送信中も
            #   rigctld へのポーリングが止まらず、direwolfのPTT(同じrigctld経由)と競合して
            #   USBバスリセット(FTX-1のCDCごと瞬断)を誘発していた。ここで明示的に立てる。
            radio_cache["tx"] = True
            aprs_last_heartbeat = time.time()
            _mod_src_orig = None  # v4.20: MOD SOURCE自動切替は保留(_ftx1_mod_source_to_usb は未使用)
            if rig_vfo_mode == "mainsub":
                _rig_set_freq(int(aprs_freq * 1_000_000))
            else:
                rigctl_cmd_priority(f"F {int(aprs_freq * 1_000_000)}")
            time.sleep(0.25)
            sym = (aprs_cfg.symbol or ">") if aprs_cfg else ">"
            comment = (getattr(aprs_cfg, "comment", "") or "").encode("ascii", errors="ignore").decode("ascii")
            info = f"!{aprs_lat(lat)}/{aprs_lon(lon)}{sym}{comment}"
            _path_str = aprs_cfg.path or ""
            _path = _path_str.split(",") if _path_str and _path_str.upper() not in ("NONE", "DIRECT") else []
            ax25 = build_ax25_ui_frame(
                src_call=aprs_cfg.callsign, src_ssid=aprs_cfg.ssid,
                dest_call=aprs_cfg.destination or "APDW18", dest_ssid=0,
                path=_path, info=info
            )
            try:
                send_kiss(kiss_wrap(ax25))
            except Exception as kiss_err:
                print(f"[APRS] KISS send failed (direwolf not running?): {kiss_err}")
                _ftx1_mod_source_restore(_mod_src_orig)
                if normal_freq:
                    if rig_vfo_mode == "mainsub": _rig_set_freq(normal_freq)
                    else: rigctl_cmd_priority(f"F {normal_freq}")
                    radio_cache["freq"] = normal_freq
                    last_user_freq_change = time.time()
                tx_in_progress = False
                radio_cache["tx"] = False
                # direwolf KISS ポートが応答するまで待つ（再起動が必要なら実施）
                if not _wait_direwolf_kiss_ready(2.0):
                    print("[APRS] restarting direwolf (KISS port not ready)")
                    subprocess.run(["pkill", "-9", "aplay"], capture_output=True)
                    time.sleep(0.5)
                    subprocess.run(["sudo", "systemctl", "restart", "direwolf"],
                                   capture_output=True, timeout=10)
                    _wait_direwolf_kiss_ready(15.0)
                else:
                    time.sleep(2)
                continue
            time.sleep(0.15)
            if wait_tx_complete(timeout=5.0):
                print("[APRS] TX complete")
            else:
                print("[APRS] TX timeout")
            _ftx1_mod_source_restore(_mod_src_orig)
            time.sleep(0.15)
            if normal_freq:
                if rig_vfo_mode == "mainsub": _rig_set_freq(normal_freq)
                else: rigctl_cmd_priority(f"F {normal_freq}")
                radio_cache["freq"] = normal_freq
                last_user_freq_change = time.time()
                time.sleep(0.15)
            tx_in_progress = False
            radio_cache["tx"] = False
            elapsed = time.time() - loop_start
            # 細切れ sleep で aprs_running=False に素早く反応する
            wait_end = time.time() + max(0, aprs_interval - elapsed)
            while time.time() < wait_end and aprs_running:
                time.sleep(0.5)
    except Exception as e:
        print(f"[APRS] thread crashed: {e}")
    finally:
        tx_in_progress = False
        radio_cache["tx"] = False
        aprs_running = False


# ---------- APRS: 無線機内蔵モデム(FTX-1 CAT)経由 ----------
# FTX-1 CATオペレーションリファレンスマニュアルの EX コマンド(表3 メニュー一覧表)に基づく。
# EX P1(2桁) P2(2桁) P3(2桁) P4(可変桁) ; 形式。rigctld の send_cmd("w <生CAT>") でそのまま無線機に転送する。
_BCN_INTERVAL_MAP = {30: 0, 60: 1, 120: 2, 180: 3, 300: 4, 600: 5}  # aprsIntervalSec(sec) -> BCN INTERVAL TIME index


# ★ EX設定コマンドは無線機が応答を返さないため、rigctldは1コマンドごとにタイムアウト(約2秒)まで
#   待ち続ける。以前は_rig_send_no_replyで0.3秒で接続を切り次のコマンドを別接続で送っていたが、
#   rigctldは接続ごとに別スレッドで処理しmutexの取得順も保証されないため、
#   BEACON TYPE OFF→AUTO の順序が入れ替わり、最終的にOFFのまま残る(AUTOにならず開始しない)ことがあった。
#   rigctldは1つの接続内のコマンドは必ず受信順に処理するので、EXコマンドは常駐の1接続で送る。
_rig_ex_sock = None
_rig_ex_sock_lock = threading.Lock()


def _rig_ex_drain(s) -> bool:
    """溜まった応答(無応答コマンドのRPRT等)を読み捨てる。接続が切れていればFalse。"""
    s.setblocking(False)
    try:
        while True:
            try:
                chunk = s.recv(4096)
            except (BlockingIOError, InterruptedError):
                return True
            if not chunk:
                return False
    except OSError:
        return False
    finally:
        s.setblocking(True)


def _rig_ex_send_locked(cmd: str, expect_reply: bool = False):
    """_rig_ex_sock_lockを保持した状態で呼ぶこと。
    ★ 設定(SET)コマンドは "W <cmd> 0"(受信0バイト)で送る。"w <cmd>" だと rigctld が
      無線機の応答を";"までタイムアウト(約2秒)待ち続け、その間 rigctld が塞がって
      poll_rig の "t" がタイムアウト連発→rigctld自動再起動→送信待ちの BEACON TYPE=AUTO
      が失われて無線機が APRS OFF のまま残ることがあった。
      Hamlib 4.7.2 の send_cmd は受信バイト数0なら読み取りをせず即座に戻る。
      問い合わせ(expect_reply=True)は応答を読むため従来どおり "w" を使う。"""
    global _rig_ex_sock
    line = f"w {cmd}" if expect_reply else f"W {cmd} 0"
    for _ in range(2):
        try:
            if _rig_ex_sock is None or not _rig_ex_drain(_rig_ex_sock):
                if _rig_ex_sock is not None:
                    try:
                        _rig_ex_sock.close()
                    except Exception:
                        pass
                _rig_ex_sock = socket.create_connection(("localhost", 4532), timeout=1.0)
            _rig_ex_sock.sendall(f"{line}\n".encode())
            _rigctl_log("rig_ex", line, "")
            return
        except Exception as e:
            print(f"[{_ts()}] [rig_ex] error '{cmd}': {e}", flush=True)
            try:
                if _rig_ex_sock is not None:
                    _rig_ex_sock.close()
            except Exception:
                pass
            _rig_ex_sock = None


def _rig_ex_send(cmd: str):
    """常駐接続でrigctldへ生CATを送る(応答は待たない)。rigctld再起動等で切れていたら繋ぎ直す。"""
    with _rig_ex_sock_lock:
        _rig_ex_send_locked(cmd)


def _rig_ex_get(p1: int, p2: int, p3: int, timeout: float = 15.0):
    """EXメニュー項目の現在値を読む。常駐接続で送るので、先に送った設定コマンドが
    すべて無線機に反映された後の値が返る。取得できなければNone。"""
    global _rig_ex_sock
    key = f"EX{p1:02d}{p2:02d}{p3:02d}"
    buf = ""
    # ★ 送信と応答読み取りを同じロック内で行う(間に他スレッドの送信が入ると、
    #   その送信前のdrainで応答が読み捨てられてしまうため)
    with _rig_ex_sock_lock:
        _rig_ex_send_locked(f"{key};", expect_reply=True)
        s = _rig_ex_sock
        if s is None:
            return None
        deadline = time.time() + timeout
        try:
            while time.time() < deadline:
                s.settimeout(max(0.1, deadline - time.time()))
                try:
                    chunk = s.recv(4096)
                except socket.timeout:
                    break
                if not chunk:
                    _rig_ex_sock = None
                    break
                buf += chunk.decode(errors="replace")
                m = re.search(key + r"(\d+);", buf)
                if m:
                    return int(m.group(1))
        except OSError as e:
            print(f"[{_ts()}] [rig_ex] read error '{key}': {e}", flush=True)
        finally:
            s.settimeout(1.0)
    print(f"[APRS/rig] {key}; no reply (buf='{buf.strip()}')", flush=True)
    return None


def _rig_ex_set(p1: int, p2: int, p3: int, p4) -> str:
    """FTX-1 の EX メニュー項目(P1/P2/P3)に値P4を設定する。rigctld経由の生CATコマンド送信。
    常駐の1接続で送るため、送った順に無線機へ反映される(_rig_ex_sock参照)。"""
    cmd = f"EX{p1:02d}{p2:02d}{p3:02d}{p4};"
    _rig_ex_send(cmd)
    print(f"[APRS/rig] {cmd} sent", flush=True)
    return ""


def _rig_beacon_auto_verified(my_seq: int) -> bool:
    """BEACON TYPEがAUTO(1)になったことを読み返して確認し、なっていなければOFF→AUTOで入れ直す。"""
    for attempt in range(3):
        if aprs_seq != my_seq:
            return False
        v = _rig_ex_get(7, 1, 1)
        print(f"[APRS/rig] verify BEACON TYPE = {v} (attempt {attempt + 1})", flush=True)
        if v == 1:
            return True
        if aprs_seq != my_seq:
            return False
        if v not in (None, 0):
            _rig_ex_set(7, 1, 1, 0)
            time.sleep(0.5)
        _rig_ex_set(7, 1, 1, 1)
    print("[APRS/rig] BEACON TYPE did not become AUTO", flush=True)
    return False


def _rig_set_vfo_freq(vfo_cmd: str, freq_hz: int) -> str:
    """MAIN(FA)/SUB(FB) VFOの周波数をCAT直接コマンドで設定する。"""
    cmd = f"{vfo_cmd}{freq_hz:09d};"
    # ★ 直後のMODEM SELECT等と順序が入れ替わらないよう、EXコマンドと同じ常駐接続で送る
    _rig_ex_send(cmd)
    print(f"[APRS/rig] {cmd} sent", flush=True)
    return ""


# v4.20: APRSで使う側(Main/Sub)がFM系でないとビーコンが出ない。FM/DATA-FM/FM-N/DATA-FM-N 以外なら FM にする。
_YAESU_FM_CODES = ("4", "A", "B", "F")


def _rig_side_mode_code(side: str) -> str:
    """Main(side="0")/Sub("1")の現在モードコード("MD04;" → "4")。読めなければ ""。"""
    with rig_lock:
        raw = _rig_query_raw(f"MD{side}")
    pre = f"MD{side}"
    return raw[len(pre):len(pre) + 1] if raw.startswith(pre) and len(raw) > len(pre) else ""


def _rig_ensure_fm(side: str, via_ex: bool = False) -> bool:
    """指定側がFM系でなければFMへ切り替える。切り替えたらTrue。"""
    code = _rig_side_mode_code(side)
    if code in _YAESU_FM_CODES:
        return False
    cmd = f"MD{side}4;"
    if via_ex:
        _rig_ex_send(cmd)   # 直前のFA/FBやEX設定と順序を揃える
    else:
        with rig_lock:
            _rig_send_no_reply(f"w {cmd}")
    print(f"[APRS] {'Sub' if side == '1' else 'Main'} mode code '{code or '?'}' -> FM ({cmd})", flush=True)
    return True


# v4.20: FTX-1 の RADIO SETTING > MODE FM > MOD SOURCE (EX 01 03 12: 0=MIC 1=USB 2=Bluetooth 3=AUTO)。
#   Bluetoothインカム運用のため Bluetooth 固定にしていると、DireWolf が USB で送る APRS の音が
#   変調に使われない(送信状態にはなるが信号が乗らない)。送信の間だけ USB にして、終わったら戻す。
_FTX1_FM_MOD_SOURCE = (1, 3, 12)


def _ftx1_mod_source_to_usb():
    """FTX-1ならFMのMOD SOURCEをUSBにし、元の値を返す(戻す必要が無ければNone)。"""
    if not _is_ftx1():
        return None
    try:
        cur = _rig_ex_get(*_FTX1_FM_MOD_SOURCE, timeout=2.0)
    except Exception:
        cur = None
    if cur is None or cur == 1:
        return None
    _rig_ex_set(*_FTX1_FM_MOD_SOURCE, 1)
    print(f"[APRS] FTX-1 FM MOD SOURCE {cur} -> USB (for DireWolf TX)", flush=True)
    time.sleep(0.15)
    return cur


def _ftx1_mod_source_restore(orig):
    if orig is None:
        return
    _rig_ex_set(*_FTX1_FM_MOD_SOURCE, orig)
    print(f"[APRS] FTX-1 FM MOD SOURCE restored -> {orig}", flush=True)


_rig_aprs_cfg_lock = threading.Lock()  # configure完了前にstartワーカーがBEACON ONしないよう直列化


def _rig_aprs_configure(cfg: "AprsConfig"):
    """無線機内蔵APRSモデムをCAT経由で設定する。direwolf/USBオーディオは一切使わない。"""
    with _rig_aprs_cfg_lock:
        _rig_aprs_configure_locked(cfg)


def _rig_aprs_configure_locked(cfg: "AprsConfig"):
    freq_hz = int(cfg.freq * 1_000_000)
    modem_sel = cfg.modem_sel if cfg.modem_sel in (1, 2, 3) else 2

    # ★ MODEM SELECT=AUTOの場合、明示的にQSYさせると無線機側で意図しない周波数に
    #   変わってしまう問題が確認されたため、AUTO時は周波数を触らない。
    #   MAIN/SUB選択時は、それぞれの側のVFOをAPRS周波数に合わせる。
    if modem_sel == 2:      # MAIN
        # (v4.20: 2画面表示だと受信できないと考えMain単独へ切り替えていたが、録音を解読して
        #  2画面表示でもUSB音声は問題ないと分かったため、表示は変えない)
        _rig_set_vfo_freq("FA", freq_hz)
        _rig_ensure_fm("0", via_ex=True)   # v4.20: モードがFMでないとビーコンが出ない
    elif modem_sel == 3:    # SUB
        _rig_set_vfo_freq("FB", freq_hz)
        _rig_ensure_fm("1", via_ex=True)

    # APRS SETTING > GENERAL > MODEM SELECT: 0:OFF 1:AUTO 2:MAIN 3:SUB
    _rig_ex_set(6, 1, 1, modem_sel)
    # APRS SETTING > GENERAL > MODEM TYPE: 0:1200bps 1:9600bps
    _rig_ex_set(6, 1, 2, 1 if cfg.baud == 9600 else 0)
    modem_sel_name = {1: "AUTO", 2: "MAIN", 3: "SUB"}.get(modem_sel, "MAIN")
    print(f"[APRS/rig] configured: modem={modem_sel_name} type={cfg.baud}bps freq={cfg.freq}MHz "
          f"(コールサイン/シンボル/位置情報は無線機側メニューで設定してください)", flush=True)
    # ★ ビーコン稼働中の設定変更(AP96→AP12切替)ではMODEM SELECT/周波数変更でAUTO BEACON
    #   タイマーが止まることがあるため、OFF→AUTOで入れ直して再始動させる。
    if aprs_running:
        my_seq = aprs_seq
        _rig_ex_set(7, 1, 1, 0)
        time.sleep(0.5)
        if aprs_running and aprs_seq == my_seq:
            _rig_ex_set(7, 1, 1, 1)
            _rig_beacon_auto_verified(my_seq)


def _rig_aprs_watch_loop():
    """無線機内蔵モデム使用時、M5からのハートビートが途絶えたらビーコンを止める安全装置。
    実際のビーコン送信タイミングは無線機自身のAUTO BEACON機能が管理するため、ここではKISS送出は行わない。"""
    global aprs_running
    while aprs_running:
        if time.time() - aprs_last_heartbeat > 15:
            print("[APRS/rig] heartbeat lost -> stopping rig beacon", flush=True)
            _rig_ex_set(7, 1, 1, 0)  # APRS BEACON > BEACON SET. > BEACON TYPE = 0:OFF
            radio_cache["tx"] = False
            aprs_running = False
            break
        time.sleep(1.0)


@app.post("/aprs_config")
def update_aprs_config(cfg: AprsConfig):
    global aprs_use_gps, aprs_manual_lat, aprs_manual_lon, aprs_cfg, aprs_notify_suppress_sec
    global _last_rig_aprs_key
    aprs_use_gps = cfg.use_gps
    aprs_manual_lat = cfg.manual_lat
    aprs_manual_lon = cfg.manual_lon
    aprs_cfg = cfg
    aprs_notify_suppress_sec = max(0, cfg.heard_suppress_sec)
    if cfg.rx_decoder:
        _set_aprs_rx_mode(cfg.rx_decoder)

    if cfg.use_rig_modem:
        # 無線機内蔵APRSモデムを使う場合、TX(CAT)自体はdirewolf/USBオーディオに一切触れない。
        # ★ CAT設定コマンドはタイムアウト・リトライを挟むと数秒かかることがあり、
        #   同期的に実行するとM5側のHTTPタイムアウトより長引いて失敗と誤判定される。
        #   DireWolf方式(direwolf再起動)と同様にバックグラウンドスレッドで実行する。
        # ★ 定期再送時に同じ設定で繰り返しCATコマンドを送らないよう、変更があった時だけ実行する。
        rig_key = (cfg.freq, cfg.baud, cfg.modem_sel)
        if rig_key != _last_rig_aprs_key:
            _last_rig_aprs_key = rig_key
            threading.Thread(target=_rig_aprs_configure, args=(cfg,), daemon=True).start()
        # ★ TXはCAT制御でもRXは別問題(オーディオデコード)なので、受信専用direwolfは
        #   別スレッドで独立に用意する。
        threading.Thread(target=_ensure_aprs_rx, args=(cfg,), daemon=True).start()
        return {"status": "ok"}

    # パストラバーサル対策: /dev/ 配下の正当なデバイス名のみ許可する
    cat_device = f"/dev/{_validate_dev_name(cfg.cat_device, 'cat_device')}"
    modem = 1200 if cfg.baud == 1200 else 9600
    new_conf = (f"ADEVICE {cfg.sound_device} {cfg.sound_device}\nCHANNEL 0\n"
                f"MYCALL {cfg.callsign}-{cfg.ssid}\nMODEM {modem}\n")
    if modem == 9600:
        new_conf += "ARATE 48000\n"
    new_conf += "KISSPORT 8001\nAGWPORT 8050\nPTT RIG 2 localhost:4532\n"

    conf_path = str(_HOME_DIR / "direwolf.conf")
    try:
        with open(conf_path) as f:
            existing_conf = f.read()
    except Exception:
        existing_conf = ""
    global _aprs_tx_conf_text
    _aprs_tx_conf_text = new_conf
    new_conf = _tx_conf_for_rx_mode(new_conf)  # v4.12: 受信=Ownなら direwolf は送信専用(入力null)
    conf_changed = existing_conf.strip() != new_conf.strip()
    _atomic_write(conf_path, new_conf)

    def _restart_and_track_rx():
        global _aprs_direwolf_conf_kind
        # ★ v4.12: DireWolfで送信していない間(APRS停止中)は direwolf を起動せず、自作デコーダで
        #   受信だけ続ける。direwolf.conf は書いてあるので、/aprs_start 時に direwolf が起動する。
        if not aprs_running:
            subprocess.run(["sudo", "systemctl", "stop", "direwolf"], capture_output=True)
            subprocess.run(["pkill", "-9", "direwolf"], capture_output=True)
            # ★ direwolf.conf は直前に送信用で上書きし、direwolf も止めたので、受信専用は作り直す
            if _aprs_direwolf_conf_kind and _aprs_direwolf_conf_kind[0] == "rx":
                _aprs_direwolf_conf_kind = None
            _ensure_aprs_rx(cfg)
            return
        # ★ v4.12: 受信方式がOwn以外なら、自作受信デコーダが持つ取込デバイスを direwolf に明け渡す
        was_own = (_aprs_direwolf_conf_kind == ("own", 1200) or _own_aprs_alive()
                   or (_aprs_direwolf_conf_kind and _aprs_direwolf_conf_kind[0] == "rx"))
        if aprs_rx_decoder != "own":
            _stop_own_aprs_rx()
        if conf_changed or was_own:
            print(f"[aprs_config] direwolf.conf changed, restarting direwolf", flush=True)
            subprocess.run(["sudo", "systemctl", "restart", "direwolf"])
        else:
            print(f"[aprs_config] direwolf.conf unchanged, skipping restart", flush=True)
        _aprs_direwolf_conf_kind = ("tx", cfg.baud)
        if cfg.enabled and aprs_rx_decoder == "own":
            _wait_direwolf_kiss_ready(15.0)
            _start_own_aprs_rx(cfg.sound_device, cfg.baud)
            _start_aprs_rx_thread_if_needed()
        elif cfg.enabled and aprs_rx_decoder != "off":
            _wait_direwolf_kiss_ready(15.0)
            _start_aprs_rx_thread_if_needed()
        else:
            global aprs_rx_running
            aprs_rx_running = False

    threading.Thread(target=_restart_and_track_rx, daemon=True).start()
    return {"status": "ok"}


@app.post("/aprs_start")
def aprs_start(cfg: AprsStart):
    global aprs_running, aprs_thread, aprs_freq, aprs_interval, aprs_last_heartbeat
    global tx_watch_thread, tx_watch_running, aprs_seq
    if aprs_cfg is None:
        return {"error": "APRS config not set"}
    # 既存ループを停止フラグだけ立てて即座に返す
    aprs_running = False
    tx_watch_running = False
    aprs_freq = cfg.freq
    aprs_interval = cfg.interval
    aprs_last_heartbeat = time.time()
    aprs_seq += 1
    my_seq = aprs_seq

    if aprs_cfg.use_rig_modem:
        # DireWolf TX モードから切り替えた場合に残存する direwolf プロセスを停止する。
        # (direwolf は PTT RIG 経由でリグを制御するため、kill しないとリグ側の PTT が残る)
        # ★ v4.20: 受信専用(PTT無し)の direwolf は止めない。止めると受信方式=DireWolf の時に
        #   内蔵モデム運用中のビーコン受信(M5/スマホへの表示)が止まってしまっていた。
        if not (_aprs_direwolf_conf_kind and _aprs_direwolf_conf_kind[0] in ("rx", "own")):
            subprocess.run(["pkill", "-9", "direwolf"], capture_output=True)
        # 受信デコーダ(自作/DireWolf)が動いていることを確認する
        threading.Thread(target=_ensure_aprs_rx, args=(aprs_cfg,), daemon=True).start()
        # 無線機内蔵モデムのAUTOビーコンを開始する。direwolf/aprs_loopのKISS送出は使わない。
        # ★ CAT設定4連続はタイムアウト・リトライを挟むと合計で数秒〜10秒近くかかることがあり、
        #   同期実行するとM5側のHTTPタイムアウトで失敗と誤判定されるため、バックグラウンドで実行する。
        def _rig_start_worker():
            # ★ 直前の/aprs_config(MODEM SELECT/周波数設定)が終わるのを待つ。
            #   BEACON TYPE=AUTOの後にMODEM SELECTやVFO周波数が変わると、無線機側の
            #   AUTO BEACONタイマーが起動しないまま(手動ビーコンを1回出すまで送信されない)になる。
            with _rig_aprs_cfg_lock:
                pass
            # ★ BEACON TYPEが既にAUTOのままだとCATで再度AUTOを書いても状態遷移が起きず、
            #   タイマーが始動しないことがあるため、一旦OFFにしてからAUTOへ遷移させる。
            _rig_ex_set(7, 1, 1, 0)    # APRS BEACON > BEACON SET. > BEACON TYPE = 0:OFF
            idx = _BCN_INTERVAL_MAP.get(cfg.interval, 1)
            _rig_ex_set(7, 2, 1, idx)  # APRS BEACON > AUTO BEACON > INTERVAL TIME
            # ★ PROPORTIONAL/DECAYがONだと静止中(移動なし)は間隔が大きく延びてしまい、
            #   設定したINTERVAL TIME通りに送信されない。固定間隔で送信させるため明示的にOFFにする。
            _rig_ex_set(7, 2, 2, 0)   # APRS BEACON > AUTO BEACON > PROPORTIONAL = 0:OFF
            _rig_ex_set(7, 2, 3, 0)   # APRS BEACON > AUTO BEACON > DECAY = 0:OFF
            # ★ ここまでの間に/aprs_stopや別のAP96/AP12切替(=新しいaprs_start)が来ていたら、
            #   このワーカーは既に古い要求。BEACON TYPE=ONで無線機を上書きせず中断する。
            #   (これが無いと、OFFにしたのにAP12押下時の遅延ワーカーが後からONに戻し
            #   「OFFにしてもビーコンが止まらない」状態になる)
            if aprs_seq != my_seq:
                print(f"[APRS/rig] start worker superseded (seq {my_seq} != {aprs_seq}), aborting before beacon ON", flush=True)
                return
            time.sleep(0.5)  # OFF→AUTOの遷移を無線機に確実に認識させる
            if aprs_seq != my_seq:
                return
            _rig_ex_set(7, 1, 1, 1)    # APRS BEACON > BEACON SET. > BEACON TYPE = 1:AUTO
            radio_cache["tx"] = False
            # ★ 実際にAUTOになったか読み返して確認し、なっていなければ入れ直す
            _rig_beacon_auto_verified(my_seq)

        threading.Thread(target=_rig_start_worker, daemon=True).start()
        # ★ 既にwatchループが生きている場合は再利用する(稼働中のプリセット切替など、
        #   aprs_running=False->True の一瞬の切り替えだけでは古いスレッドが
        #   確実に終了するとは限らないため、二重起動を避けて明示的にチェックする)
        watch_alive = aprs_thread is not None and aprs_thread.is_alive()
        aprs_running = True
        if not watch_alive:
            aprs_thread = threading.Thread(target=_rig_aprs_watch_loop, daemon=True)
            aprs_thread.start()
        return {"status": "starting (rig internal modem)"}

    def _start_worker():
        global aprs_running, aprs_thread, tx_watch_thread, tx_watch_running
        # 古いスレッドが終了するまで最大 3s 待つ（2スレッド起動防止）
        old = aprs_thread
        if old and old.is_alive():
            old.join(timeout=3.0)
        # KISS ポートが開くまで待つ（Pi Zero は Hamlib 初期化で ~10s かかる）
        subprocess.run(["pkill", "-9", "aplay"], capture_output=True)
        # ★ v4.12: 受信方式がOwnなら自作デコーダ(8002)はそのまま受信を続け、direwolf は送信専用で動かす。
        #   それ以外は取込デバイスを direwolf に渡すため止める。
        if aprs_rx_decoder != "own":
            _stop_own_aprs_rx()
        time.sleep(0.5)
        # ★ v4.12: 受信方式=direwolf で受信専用conf(PTT無し)のdirewolfが動いていたら、
        #   送信用confに戻して再起動する(そのままだとビーコンが送信されない)。
        global _aprs_direwolf_conf_kind
        _set_dw_flag(None)
        if _aprs_direwolf_conf_kind and _aprs_direwolf_conf_kind[0] in ("rx", "own"):
            if _aprs_tx_conf_text:
                _atomic_write(str(_HOME_DIR / "direwolf.conf"), _tx_conf_for_rx_mode(_aprs_tx_conf_text))
            subprocess.run(["sudo", "systemctl", "restart", "direwolf"], capture_output=True, timeout=15)
            _aprs_direwolf_conf_kind = ("tx", aprs_cfg.baud if aprs_cfg else 1200)
        # ★ v4.12: 送信していない間は direwolf を止めて自作デコーダで受信しているので、
        #   ここで起動する(KISS待ち20秒を待たずにすぐ起動)。
        if subprocess.run(["pgrep", "-x", "direwolf"], capture_output=True).returncode != 0:
            subprocess.run(["sudo", "systemctl", "start", "direwolf"],
                           capture_output=True, timeout=10)
        if not _wait_direwolf_kiss_ready(20.0):
            if subprocess.run(["pgrep", "-x", "direwolf"], capture_output=True).returncode != 0:
                print("[aprs_start] direwolf not running, starting")
                subprocess.run(["sudo", "systemctl", "start", "direwolf"],
                               capture_output=True, timeout=10)
                _wait_direwolf_kiss_ready(15.0)
            else:
                print("[aprs_start] KISS port not ready after 20s, proceeding anyway")
        aprs_running = True
        aprs_thread = threading.Thread(target=aprs_loop, daemon=True)
        aprs_thread.start()
        tx_watch_running = True
        tx_watch_thread = threading.Thread(target=watch_direwolf_tx, daemon=True)
        tx_watch_thread.start()
        # Start KISS RX monitor thread so received beacons are captured even when
        # /aprs_config was not called first (e.g. panel button tap from iOS).
        _start_aprs_rx_thread_if_needed()

    threading.Thread(target=_start_worker, daemon=True).start()
    return {"status": "starting"}


@app.post("/aprs_stop")
def aprs_stop():
    global aprs_running, poll_enabled, tx_watch_running, last_ptt_state, aprs_seq, aprs_rx_running
    global _last_rig_aprs_key
    poll_enabled = True
    aprs_running = False
    tx_watch_running = False
    aprs_seq += 1  # 実行中/待機中のstartワーカーを無効化(ビーコンONで上書きされるのを防ぐ)
    _last_rig_aprs_key = None  # 次回 start 時に必ずCAT設定を再適用する

    # リグ内蔵APRSモデムのAUTO BEACONを常に無効化する。
    # use_rig_modem/aprs_cfg の状態によらず送信する。サーバー状態の不整合時も確実に止めるため。
    # 非FTX-1機種ではコマンドが失敗するがログ出力のみで副作用なし。
    _rig_ex_set(7, 1, 1, 0)  # APRS BEACON > BEACON SET. > BEACON TYPE = 0:OFF

    if aprs_cfg is not None and aprs_cfg.use_rig_modem:
        # DireWolf TX モードから切り替えた場合に残存する PTT 制御を解除する。
        rigctl_cmd_priority("T 0")
        subprocess.run(["pkill", "-9", "direwolf"], capture_output=True)
        last_ptt_state = 0
        radio_cache["tx"] = False
        # ★ TXは止めるが、APRS機能自体(cfg.enabled)がONならAUTO BEACON以外の局からの
        #   受信は引き続き拾えるよう、受信専用direwolfへ切り替えて維持する。
        threading.Thread(target=_ensure_aprs_rx, args=(aprs_cfg,), daemon=True).start()
        return {"status": "stopped (rig internal modem)"}

    rigctl_cmd_priority("T 0")
    radio_cache["tx"] = False
    last_ptt_state = 0
    if aprs_cfg is not None and aprs_cfg.enabled:
        # ★ TX(PTT/MYCALL込み)設定は不要になったが、APRS機能自体はONのままなので
        #   direwolfをkillせず、受信専用設定に切り替えて受信だけ継続する。
        threading.Thread(target=_ensure_aprs_rx, args=(aprs_cfg,), daemon=True).start()
    else:
        subprocess.run(["pkill", "-9", "direwolf"], capture_output=True)
        _stop_own_aprs_rx()
        aprs_rx_running = False
    return {"status": "stopped"}


@app.get("/aprs_notify")
def aprs_notify():
    """無線機のような「ビーコン受信」ポップアップ用。溜まっている未取得の通知イベントを
    払い出して(=消費して)返す。M5はこれをメイン画面表示中、数秒おきにポーリングする。"""
    global aprs_notify_queue
    with aprs_heard_lock:
        events = list(aprs_notify_queue)
        aprs_notify_queue = []
    return {"events": events}


@app.get("/aprs_notify_android")
def aprs_notify_android():
    """Android用のビーコン受信通知キュー。M5の/aprs_notifyとは独立して管理される。"""
    global aprs_notify_queue_android
    with aprs_heard_lock:
        events = list(aprs_notify_queue_android)
        aprs_notify_queue_android = []
    return {"events": events}


@app.get("/aprs_received")
def aprs_received():
    now = time.time()
    with aprs_heard_lock:
        stations = [
            {**{k: v for k, v in e.items() if k != "heard_at"}, "age_sec": int(now - e["heard_at"])}
            for e in aprs_heard
        ]
    return {"stations": stations}


@app.post("/aprs_heartbeat")
def aprs_heartbeat():
    global aprs_last_heartbeat
    aprs_last_heartbeat = time.time()
    return {"status": "ok"}


class AprsRxDecoderReq(BaseModel):
    mode: str


@app.get("/aprs_rx_decoder")
def get_aprs_rx_decoder():
    """v4.12: 受信デコード方式 own(自作)/direwolf/off と、自作デコーダの対応ボーレート"""
    return {"mode": aprs_rx_decoder, "modes": list(_APRS_RX_MODES), "own_bauds": [1200, 9600],
            "baud": aprs_cfg.baud if aprs_cfg else 1200}


@app.post("/aprs_rx_decoder")
def set_aprs_rx_decoder(req: AprsRxDecoderReq):
    m = (req.mode or "").strip().lower()
    if m not in _APRS_RX_MODES:
        raise HTTPException(status_code=400, detail=f"mode must be one of {_APRS_RX_MODES}")
    changed = _set_aprs_rx_mode(m)
    if changed and aprs_cfg is not None:
        threading.Thread(target=_ensure_aprs_rx, args=(aprs_cfg,), daemon=True).start()
    elif changed and m != "off":
        threading.Thread(target=_start_aprs_rx_thread_if_needed, daemon=True).start()
    return {"status": "ok", "mode": aprs_rx_decoder}


@app.post("/gps")
def update_gps(data: GPSData):
    global latest_gps
    latest_gps = {"lat": data.lat, "lon": data.lon}
    return {"status": "ok"}


@app.get("/gps")
def get_gps():
    return latest_gps


# v4.12: 受信表示(コンパスの距離/方角)専用の自局位置。スマホアプリ(Android/iOS)が定期的に送り、
#   M5が取得して使う。送信(ビーコン)用の /gps (latest_gps) とは分けて、送信側の動作は変えない。
@app.post("/my_position")
def update_my_position(data: GPSData):
    global latest_rx_pos
    if data.lat == 0.0 and data.lon == 0.0:
        return {"status": "ignored"}
    latest_rx_pos = {"lat": data.lat, "lon": data.lon, "ts": time.time(),
                     "src": (data.src or "app")[:16]}
    return {"status": "ok"}


@app.get("/my_position")
def get_my_position():
    ts = latest_rx_pos["ts"]
    age = round(time.time() - ts, 1) if ts > 0 else -1
    return {"lat": latest_rx_pos["lat"], "lon": latest_rx_pos["lon"],
            "age": age, "src": latest_rx_pos["src"]}


@app.post("/admin/update")
async def admin_update(request: Request):
    """api.py をアップデートしてサービスを再起動する"""
    content = await request.body()
    if not content:
        raise HTTPException(status_code=400, detail="Empty body")
    # Python 構文チェック
    try:
        compile(content.decode("utf-8"), "<api.py>", "exec")
    except SyntaxError as e:
        raise HTTPException(status_code=422, detail=f"Syntax error: {e}")
    # 書き込み先パスを決定（_HOME_DIR 経由でユーザー名に依存しない）
    api_path = _HOME_DIR / "fastapi" / "api.py"
    if not api_path.parent.exists():
        api_path = Path(__file__).resolve()
    bak_path = api_path.with_suffix(".py.bak_update")
    try:
        if api_path.exists():
            import shutil
            shutil.copy2(api_path, bak_path)
        api_path.write_bytes(content)
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Write failed: {e}")
    def _restart():
        import time as _time
        _time.sleep(0.5)
        _ensure_venv_numpy()
        # 方法1: sudo -n systemctl (NOPASSWD 設定済みの場合) — 各サービスを個別に試行
        # ★ 必ず fastapi-audio(別プロセス, :50000)を先に再起動する。fastapi(:8000)は
        #   このスレッドが動いている自プロセスなので、`systemctl restart fastapi` を先に
        #   呼ぶとその呼び出し中に自分が SIGTERM で終了し、後続の fastapi-audio 再起動が
        #   一度も実行されない。その結果、音声ストリーム側だけ旧 api.py のまま残っていた。
        try:
            subprocess.run(["sudo", "-n", "systemctl", "restart", "fastapi-audio"],
                           capture_output=True, timeout=20)
        except Exception as e:
            print(f"[admin_update] fastapi-audio restart skipped: {e}", flush=True)
        r = subprocess.run(
            ["sudo", "-n", "systemctl", "restart", "fastapi"],
            capture_output=True, timeout=10
        )
        if r.returncode == 0:
            return
        # 方法2: sudo 不可 → nohup スクリプト + SIGTERM
        # systemd が Restart= で再起動するケースと手動起動のケースを両立するため
        # 「uvicorn が起動していなければ起動する」チェックを入れて2重起動を防ぐ
        restart_sh = (
            "#!/bin/bash\n"
            "sleep 2\n"
            "pkill -TERM -f 'uvicorn api' 2>/dev/null || true\n"
            "sleep 1\n"
            "pkill -9 -f 'uvicorn api' 2>/dev/null || true\n"
            "sleep 15\n"
            # systemd が既に再起動していれば何もしない (Pi Zero は ~10-15s かかる)
            "if pgrep -f 'uvicorn api' >/dev/null 2>&1; then\n"
            "  exit 0\n"
            "fi\n"
            f"cd {_FASTAPI_DIR}\n"
            f"{_VENV_PY.replace('python3','uvicorn')} api:app --host 0.0.0.0 --port 8000 "
            ">>/tmp/uvicorn_restart.log 2>&1 &\n"
            f"{_VENV_PY.replace('python3','uvicorn')} api:app --host 0.0.0.0 --port 50000 "
            ">>/tmp/uvicorn_audio_restart.log 2>&1\n"
        )
        sh = "/tmp/_fastapi_restart.sh"
        with open(sh, "w") as _f:
            _f.write(restart_sh)
        os.chmod(sh, 0o755)
        subprocess.Popen(
            ["nohup", "bash", sh],
            stdout=open("/tmp/uvicorn_restart.log", "w"),
            stderr=subprocess.STDOUT,
            start_new_session=True,
        )
        # 現プロセスも SIGTERM で終了 (systemd Restart=on-failure があれば自動再起動)
        _time.sleep(0.5)
        os.kill(os.getpid(), signal.SIGTERM)
    threading.Thread(target=_restart, daemon=True).start()
    return {"status": "ok", "message": "restarting"}


@app.post("/admin/update_cw_bridge")
async def admin_update_cw_bridge(request: Request):
    """cw_bridge.py をアップデートして再起動する"""
    content = await request.body()
    if not content:
        raise HTTPException(status_code=400, detail="Empty body")
    try:
        compile(content.decode("utf-8"), "<cw_bridge.py>", "exec")
    except SyntaxError as e:
        raise HTTPException(status_code=422, detail=f"Syntax error: {e}")
    bridge_path = Path(_CW_BRIDGE_PY)
    bak_path = Path(_CW_BRIDGE_PY + ".bak")
    try:
        if bridge_path.exists():
            import shutil
            shutil.copy2(bridge_path, bak_path)
        bridge_path.write_bytes(content)
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Write failed: {e}")
    # cw_bridge プロセスを再起動
    global _cw_bridge_proc, _cw_bridge_port
    with _cw_bridge_lock:
        saved_port = _cw_bridge_port
        if _cw_bridge_proc and _cw_bridge_proc.poll() is None:
            _cw_bridge_proc.terminate()
            try:
                _cw_bridge_proc.wait(timeout=2)
            except Exception:
                _cw_bridge_proc.kill()
        try:
            subprocess.run(["pkill", "-f", "cw_bridge.py"], timeout=3)
            time.sleep(0.5)
        except Exception:
            pass
        _cw_bridge_proc = None
        if saved_port:
            try:
                _cw_bridge_proc = subprocess.Popen(_cw_bridge_cmd(saved_port, _cw_bridge_keying))
                _cw_bridge_port = saved_port
            except Exception as e:
                return {"status": "updated", "restart": f"failed: {e}"}
    return {"status": "ok", "message": "cw_bridge updated and restarted"}



@app.post("/admin/setup")
async def admin_setup(request: Request):
    """create_api.sh を受け取りホームディレクトリに保存してバックグラウンド実行する"""
    content = await request.body()
    if not content:
        raise HTTPException(status_code=400, detail="Empty body")
    script_path = _HOME_DIR / "create_api.sh"
    try:
        script_path.write_bytes(content)
        script_path.chmod(0o755)
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Write failed: {e}")
    log_path = "/tmp/create_api.log"
    subprocess.Popen(
        ["bash", str(script_path)],
        stdout=open(log_path, "w"),
        stderr=subprocess.STDOUT,
        cwd=str(_HOME_DIR),
        start_new_session=True,
        env={**os.environ, "WRC_LANG": _ui_lang},   # v4.21: スクリプトの表示言語をアプリに合わせる
    )
    return {"status": "ok", "message": f"setup running in background, log: {log_path}"}


# ─── ACARS 受信 (v4.12) ──────────────────────────────────────────────────────
# 自作デコーダ acars_rx.py(numpyのみ)を別プロセスで起動する。マスターは FastAPI フォルダの
# acars_rx.py。下の _ACARS_DECODER_SRC に同じ内容を埋め込み、起動時に ~/acars_rx.py へ書き出す
# (アプリの Update Pi は api.py だけ送るため)。acars_rx.py を直したら埋め込みも更新すること。
# リグは AM・スケルチOFFで 131.450MHz(日本の主波)。取込は FT8 と同じデータ音声デバイス(48kHz)。
# 受信内容は特定の相手方あての通信(電波法59条)。画面表示と Pi 内のログ保存のみで、外部送信はしない。
from collections import deque as _acars_deque

_ACARS_DECODER_PATH = _HOME_DIR / "acars_rx.py"
_ACARS_DECODER_SRC = r'''#!/usr/bin/env python3
"""
acars_rx.py - 自作の VHF ACARS (Plain Old ACARS, 2400bps AM-MSK) 受信デコーダ
WifiRigCTRL (Raspberry Pi / FastAPI) 組み込み用。依存は numpy のみ。

リグを AM・スケルチOFFで 131.450MHz(日本の ACARS 主波)に合わせ、その受信音声をデコードする。

処理の流れ:
  音声(int16) → バンドパス(600-3000Hz) → 1800Hzで複素ベースバンドへ → ローパス
  → 瞬時周波数(位相差) → DPLLでビット境界を再生し 1ビット分の位相の進みで判定
    (MSK: 2400Hz=+π/2/bit → '1', 1200Hz=-π/2/bit → '0')
  → NRZS復号(1=前ビットと同じ, 0=反転) → SYN SYN(反転も可)で同期 → SOH
  → 文字(7bit ASCII + 奇数パリティ, LSB先送り) → ETX/ETB → BCS(CRC-16/KERMIT) 検査
  → 1ビット誤り訂正(CRC不一致時) → フィールド解析(モード/登録記号/ラベル/便名/本文)

使い方(単体):
  python3 acars_rx.py --device plughw:CARD=CODEC,DEV=0 --rate 48000   (arecord を内部起動)
  arecord -D plughw:1,0 -r 48000 -f S16_LE -c 1 -t raw | python3 acars_rx.py --rate 48000
  python3 acars_rx.py --wav test.wav        (多チャンネルWAVは各チャンネルを個別にデコード)
  → 1メッセージ1行の JSON を標準出力へ

組み込み:
  dec = AcarsDecoder(sample_rate=16000, on_message=callback)
  dec.feed(int16_numpy_array)

注意: ACARS は特定の相手方あての通信。電波法59条により、受信内容を他人に漏らす・窃用することは
禁止されている。本デコーダは受信者本人が画面で見るためだけのもので、外部送信機能は持たない。
"""
from __future__ import annotations

import json
import math
import sys
import time
from typing import Callable, List, Optional

import numpy as np

BAUD = 2400.0
CENTER_HZ = 1800.0

SYN = 0x16
SOH = 0x01
STX = 0x02
ETX_P = 0x83   # ETX(0x03) + 奇数パリティ
ETB_P = 0x97   # ETB(0x17) + 奇数パリティ
DEL = 0x7F
MAX_BLOCK = 240


# ---------------------------------------------------------------------------
# CRC-16/KERMIT (反転多項式 0x8408, 初期値 0) — BCS 込みで計算して 0 なら正常
# ---------------------------------------------------------------------------
def _make_crc_table():
    tbl = []
    for i in range(256):
        c = i
        for _ in range(8):
            c = (c >> 1) ^ 0x8408 if c & 1 else c >> 1
        tbl.append(c)
    return tbl


_CRC = _make_crc_table()


def crc_kermit(data) -> int:
    crc = 0
    for b in data:
        crc = (crc >> 8) ^ _CRC[(crc ^ b) & 0xFF]
    return crc


def _odd_parity_ok(b: int) -> bool:
    return bin(b & 0xFF).count("1") % 2 == 1


# ---------------------------------------------------------------------------
# DSP 部品 (ストリーミング)
# ---------------------------------------------------------------------------
def _lowpass(fs: float, fc: float, taps: int) -> np.ndarray:
    n = np.arange(taps) - (taps - 1) / 2.0
    h = 2 * fc / fs * np.sinc(2 * fc / fs * n) * np.blackman(taps)
    return h / np.sum(h)


def _bandpass(fs: float, lo: float, hi: float, taps: int) -> np.ndarray:
    n = np.arange(taps) - (taps - 1) / 2.0
    lp = lambda fc: 2 * fc / fs * np.sinc(2 * fc / fs * n)
    h = (lp(hi) - lp(lo)) * np.blackman(taps)
    g = abs(np.sum(h * np.exp(-2j * np.pi * CENTER_HZ / fs * np.arange(taps))))
    return h / g


class _StreamFIR:
    def __init__(self, h: np.ndarray, dtype=np.float64):
        self.h = h
        self.hist = np.zeros(len(h) - 1, dtype=dtype)

    def process(self, x: np.ndarray) -> np.ndarray:
        buf = np.concatenate([self.hist, x])
        y = np.convolve(buf, self.h, mode="valid")
        self.hist = buf[-(len(self.h) - 1):]
        return y


# ---------------------------------------------------------------------------
# ビット同期 + フレーム復元 (1スライサ分)
# ---------------------------------------------------------------------------
class _Framer:
    WSYN, SYN2, SOH1, TXT, CRC1, CRC2 = range(6)

    def __init__(self, fs: float, on_block: Callable[[bytes, int, float], None],
                 pll_gain: float):
        self.step = BAUD / fs
        self.phase = 0.0          # [-0.5, 0.5) 境界=0
        self.acc = 0.0            # 現在ビットの位相の進み(積分)
        self.prev_sign = 0
        self.pll_gain = pll_gain
        self.on_block = on_block
        self.data = 1             # NRZS 復号の直前データビット
        self.inv = 0
        self.state = self.WSYN
        self.shreg = 0
        self.byte = 0
        self.nbits = 0
        self.buf = bytearray()
        self.crc = bytearray()
        self.lvl_sum = 0.0
        self.lvl_n = 0

    # 1サンプルずつ: d = 瞬時周波数(rad/sample), lvl = 振幅
    def process(self, d: np.ndarray, lvl: np.ndarray):
        phase, step, acc, prev_sign = self.phase, self.step, self.acc, self.prev_sign
        g = self.pll_gain
        for i in range(len(d)):
            v = d[i]
            s = 1 if v > 0 else -1
            if s != prev_sign:
                # 周波数の符号が変わった点 = ビット境界。位相を 0 側へ引き込む
                phase *= g
                prev_sign = s
            acc += v
            old = phase
            phase += step
            if phase >= 0.5:
                phase -= 1.0
            if old < 0.0 <= phase:
                # ビット境界を通過 → 直前1ビットを判定
                self._tone_bit(1 if acc > 0 else 0, lvl[i])
                acc = 0.0
        self.phase, self.acc, self.prev_sign = phase, acc, prev_sign

    def _tone_bit(self, t: int, lvl: float):
        # NRZS: 2400Hz(t=1) = 前と同じ, 1200Hz(t=0) = 反転
        if t == 0:
            self.data ^= 1
        self._data_bit(self.data, lvl)

    def _data_bit(self, b: int, lvl: float):
        st = self.state
        if st == self.WSYN:
            self.shreg = ((self.shreg >> 1) | (b << 7)) & 0xFF
            if self.shreg == SYN or self.shreg == (~SYN & 0xFF):
                self.inv = 0 if self.shreg == SYN else 1
                self.state = self.SYN2
                self.byte = 0
                self.nbits = 0
            return
        b ^= self.inv
        self.byte |= b << self.nbits
        self.nbits += 1
        self.lvl_sum += lvl
        self.lvl_n += 1
        if self.nbits < 8:
            return
        c = self.byte
        self.byte = 0
        self.nbits = 0
        if st == self.SYN2:
            self.state = self.SOH1 if c == SYN else self.WSYN
            self.shreg = 0
        elif st == self.SOH1:
            if c == SOH:
                self.state = self.TXT
                self.buf = bytearray()
                self.lvl_sum = 0.0
                self.lvl_n = 0
            else:
                self.state = self.WSYN
                self.shreg = 0
        elif st == self.TXT:
            self.buf.append(c)
            if c in (ETX_P, ETB_P) and len(self.buf) >= 13:
                self.state = self.CRC1
            elif len(self.buf) > MAX_BLOCK:
                self.state = self.WSYN
                self.shreg = 0
        elif st == self.CRC1:
            self.crc = bytearray([c])
            self.state = self.CRC2
        elif st == self.CRC2:
            self.crc.append(c)
            lvl_avg = self.lvl_sum / max(1, self.lvl_n)
            self.on_block(bytes(self.buf) + bytes(self.crc), self.inv, lvl_avg)
            self.state = self.WSYN
            self.shreg = 0


# ---------------------------------------------------------------------------
# 復調器 + 誤り訂正 + 解析
# ---------------------------------------------------------------------------
def _fix_block(blk: bytes) -> Optional[bytes]:
    """CRC が合えばそのまま、合わなければ1ビット誤りを探して訂正(BCS部分は除く)"""
    if crc_kermit(blk) == 0:
        return blk
    data = bytearray(blk)
    n = len(data) - 2
    for i in range(n):
        orig = data[i]
        for k in range(8):
            data[i] = orig ^ (1 << k)
            if crc_kermit(data) == 0:
                # 訂正後の文字のパリティも正しいことを確認(誤訂正防止)
                if _odd_parity_ok(data[i]) or i == n - 1:
                    return bytes(data)
        data[i] = orig
    return None


def parse_block(blk: bytes) -> dict:
    """blk: モード〜ETX/ETB(パリティ付き) + BCS2バイト"""
    body = blk[:-2]
    parity_err = sum(0 if _odd_parity_ok(b) else 1 for b in body)
    t = bytes(b & 0x7F for b in body)
    mode = chr(t[0])
    reg = t[1:8].decode("ascii", "replace")
    ack = t[8]
    label = t[9:11].decode("ascii", "replace")
    blk_id = chr(t[11])
    end = t[-1]
    text = ""
    if t[12] == STX:
        text = t[13:-1].decode("ascii", "replace")
    downlink = blk_id.isdigit()
    msg = {
        "mode": mode,
        "reg": reg.replace(".", "").strip(),
        "ack": "!" if ack == 0x15 else chr(ack),
        "label": label.replace("\x7f", "d"),
        "blk_id": blk_id,
        "dir": "dl" if downlink else "ul",
        "more": end == 0x17,           # ETB = 続きのブロックあり
        "text": text,
        "parity_err": parity_err,
    }
    if downlink and len(text) >= 10:
        msg["msg_no"] = text[0:4]
        msg["flight"] = text[4:10].strip()
        msg["text"] = text[10:]
    return msg


# ---------------------------------------------------------------------------
# v4.12: 表示用の付加情報 (航空会社名・ラベルの意味・位置)。アプリはこれを描画するだけ。
# ---------------------------------------------------------------------------
import re as _re

# 便名先頭2文字(IATA) → 航空会社
AIRLINES = {
    "JL": "JAL", "NH": "ANA", "NU": "JTA", "BC": "Skymark", "MM": "Peach",
    "GK": "Jetstar Japan", "IJ": "Spring Japan", "7G": "StarFlyer", "HD": "AIRDO",
    "6J": "Solaseed Air", "JH": "FDA", "NQ": "Air Japan", "EH": "ANA Wings",
    "KZ": "Nippon Cargo", "ZG": "ZIPAIR", "OC": "Oriental Air Bridge", "RC": "RAC",
    "KE": "Korean Air", "OZ": "Asiana", "7C": "Jeju Air", "LJ": "Jin Air",
    "TW": "T'way", "BX": "Air Busan", "ZE": "Eastar Jet", "RS": "Air Seoul",
    "CI": "China Airlines", "BR": "EVA Air", "JX": "STARLUX", "IT": "Tigerair Taiwan",
    "CX": "Cathay Pacific", "UO": "HK Express", "HX": "Hong Kong Airlines",
    "CA": "Air China", "MU": "China Eastern", "CZ": "China Southern", "HO": "Juneyao",
    "9C": "Spring Airlines", "SQ": "Singapore", "TR": "Scoot", "TG": "Thai",
    "VN": "Vietnam Airlines", "VJ": "VietJet", "PR": "Philippine", "5J": "Cebu Pacific",
    "MH": "Malaysia", "D7": "AirAsia X", "GA": "Garuda", "QF": "Qantas", "JQ": "Jetstar",
    "NZ": "Air New Zealand", "UA": "United", "AA": "American", "DL": "Delta",
    "HA": "Hawaiian", "AC": "Air Canada", "AS": "Alaska", "LH": "Lufthansa",
    "AF": "Air France", "BA": "British Airways", "KL": "KLM", "AY": "Finnair",
    "EK": "Emirates", "QR": "Qatar", "EY": "Etihad", "TK": "Turkish", "AI": "Air India",
    "FX": "FedEx", "5X": "UPS", "PO": "Polar Air Cargo", "5Y": "Atlas Air",
    "K4": "Kalitta Air", "CV": "Cargolux", "OM": "MIAT",
}

# ラベル → (カテゴリ, 英語, 日本語)。カテゴリは色分け用。
LABELS = {
    "_d": ("link", "General response / ACK", "応答(ACK)"),
    "SQ": ("link", "Ground station squitter", "地上局ビーコン"),
    "Q0": ("link", "Link test", "リンクテスト"),
    "QP": ("oooi", "OUT (left gate)", "OUT(出発)"),
    "QQ": ("oooi", "OFF (takeoff)", "OFF(離陸)"),
    "QR": ("oooi", "ON (landing)", "ON(着陸)"),
    "QS": ("oooi", "IN (at gate)", "IN(到着)"),
    "15": ("pos", "Position report", "位置通報"),
    "16": ("pos", "Position / weather", "位置・気象"),
    "57": ("pos", "Position report", "位置通報"),
    "H1": ("fms", "FMS / CMU message", "FMS・機上装置"),
    "B6": ("atc", "ADS-C", "ADS-C"),
    "A6": ("atc", "ADS-C request", "ADS-C要求"),
    "AA": ("atc", "ATC (CPDLC)", "管制(CPDLC)"),
    "BA": ("atc", "ATC (CPDLC)", "管制(CPDLC)"),
    "A9": ("atc", "ATIS request", "ATIS要求"),
    "B9": ("atc", "ATIS", "ATIS"),
    "5U": ("wx", "Weather request", "気象要求"),
    "RA": ("ops", "Uplink to cockpit", "操縦室あて"),
    "C1": ("ops", "Uplink to cockpit", "操縦室あて"),
    "54": ("ops", "Voice contact request", "音声連絡要求"),
    "5Z": ("ops", "Airline operations", "運航(会社)"),
    "80": ("ops", "Airline operations", "運航(会社)"),
}

# 位置の書式 (航空会社・装置ごとにまちまち):
#   N35123E139456 / N3512.3 E13945.6 / N3540.1/E13950.2 (度分+1/10分)
#   N3512E13945 / N 3512,E 13945 (度分)
#   N35.123 E139.456 / N 35.680,E139.770 (10進度)
_SEP = r"[\s,/]{0,3}"
_POS_DEC = _re.compile(r"([NS])\s?(\d{1,2}\.\d{2,})" + _SEP + r"([EW])\s?(\d{1,3}\.\d{2,})")
_POS_DMT = _re.compile(r"([NS])\s?(\d{2})(\d{2})\.?(\d)" + _SEP + r"([EW])\s?(\d{3})(\d{2})\.?(\d)(?!\d)")
_POS_DM = _re.compile(r"([NS])\s?(\d{2})(\d{2})" + _SEP + r"([EW])\s?(\d{3})(\d{2})(?![\d.])")
# 地上局スコーク(ラベル SQ): 02XAHNDRJTT13533N13947EV136975/ → RJTT 35°33'N 139°47'E
_SQ = _re.compile(r"02X.([A-Z]{3})([A-Z]{4})\d?(\d{2})(\d{2})([NS])(\d{3})(\d{2})([EW])")


def _ok(lat, lon):
    return -90 <= lat <= 90 and -180 <= lon <= 180 and not (lat == 0 and lon == 0)


def parse_position(text: str):
    m = _POS_DEC.search(text)
    if m:
        lat = float(m.group(2)); lon = float(m.group(4))
        if m.group(1) == "S": lat = -lat
        if m.group(3) == "W": lon = -lon
        return (round(lat, 4), round(lon, 4)) if _ok(lat, lon) else None
    m = _POS_DMT.search(text)
    if m and int(m.group(3)) < 60 and int(m.group(7)) < 60:
        lat = int(m.group(2)) + (int(m.group(3)) + int(m.group(4)) / 10) / 60
        lon = int(m.group(6)) + (int(m.group(7)) + int(m.group(8)) / 10) / 60
        if m.group(1) == "S": lat = -lat
        if m.group(5) == "W": lon = -lon
        return (round(lat, 4), round(lon, 4)) if _ok(lat, lon) else None
    m = _POS_DM.search(text)
    if m and int(m.group(3)) < 60 and int(m.group(6)) < 60:
        lat = int(m.group(2)) + int(m.group(3)) / 60
        lon = int(m.group(5)) + int(m.group(6)) / 60
        if m.group(1) == "S": lat = -lat
        if m.group(4) == "W": lon = -lon
        return (round(lat, 4), round(lon, 4)) if _ok(lat, lon) else None
    return None


def parse_squitter(text: str):
    m = _SQ.search(text)
    if not m:
        return None
    lat = int(m.group(3)) + int(m.group(4)) / 60
    lon = int(m.group(6)) + int(m.group(7)) / 60
    if m.group(5) == "S": lat = -lat
    if m.group(8) == "W": lon = -lon
    if not _ok(lat, lon):
        return None
    return {"gs_iata": m.group(1), "gs_icao": m.group(2), "gs_lat": round(lat, 4), "gs_lon": round(lon, 4)}


# 登録記号の国籍記号 → (ISO2, 英語, 日本語)。長い記号から照合する。
_REG_PREFIX = {
    "JA": ("JP", "Japan", "日本"), "N": ("US", "United States", "アメリカ"),
    "HL": ("KR", "South Korea", "韓国"), "P": ("KP", "North Korea", "北朝鮮"),
    "B": ("CN", "China", "中国"), "VH": ("AU", "Australia", "オーストラリア"),
    "ZK": ("NZ", "New Zealand", "ニュージーランド"), "C": ("CA", "Canada", "カナダ"),
    "G": ("GB", "United Kingdom", "イギリス"), "D": ("DE", "Germany", "ドイツ"),
    "F": ("FR", "France", "フランス"), "PH": ("NL", "Netherlands", "オランダ"),
    "OH": ("FI", "Finland", "フィンランド"), "EI": ("IE", "Ireland", "アイルランド"),
    "EC": ("ES", "Spain", "スペイン"), "I": ("IT", "Italy", "イタリア"),
    "HB": ("CH", "Switzerland", "スイス"), "OE": ("AT", "Austria", "オーストリア"),
    "SE": ("SE", "Sweden", "スウェーデン"), "LN": ("NO", "Norway", "ノルウェー"),
    "OY": ("DK", "Denmark", "デンマーク"), "OO": ("BE", "Belgium", "ベルギー"),
    "LX": ("LU", "Luxembourg", "ルクセンブルク"), "CS": ("PT", "Portugal", "ポルトガル"),
    "SX": ("GR", "Greece", "ギリシャ"), "SP": ("PL", "Poland", "ポーランド"),
    "OK": ("CZ", "Czechia", "チェコ"), "HA": ("HU", "Hungary", "ハンガリー"),
    "YR": ("RO", "Romania", "ルーマニア"), "LZ": ("BG", "Bulgaria", "ブルガリア"),
    "9H": ("MT", "Malta", "マルタ"), "M": ("IM", "Isle of Man", "マン島"),
    "2": ("GG", "Guernsey", "ガーンジー"), "TC": ("TR", "Turkey", "トルコ"),
    "RA": ("RU", "Russia", "ロシア"), "RF": ("RU", "Russia", "ロシア"),
    "UR": ("UA", "Ukraine", "ウクライナ"), "EW": ("BY", "Belarus", "ベラルーシ"),
    "UP": ("KZ", "Kazakhstan", "カザフスタン"), "UK": ("UZ", "Uzbekistan", "ウズベキスタン"),
    "4L": ("GE", "Georgia", "ジョージア"), "4K": ("AZ", "Azerbaijan", "アゼルバイジャン"),
    "A6": ("AE", "UAE", "アラブ首長国連邦"), "A7": ("QA", "Qatar", "カタール"),
    "A4O": ("OM", "Oman", "オマーン"), "A9C": ("BH", "Bahrain", "バーレーン"),
    "9K": ("KW", "Kuwait", "クウェート"), "HZ": ("SA", "Saudi Arabia", "サウジアラビア"),
    "4X": ("IL", "Israel", "イスラエル"), "JY": ("JO", "Jordan", "ヨルダン"),
    "EP": ("IR", "Iran", "イラン"), "SU": ("EG", "Egypt", "エジプト"),
    "ET": ("ET", "Ethiopia", "エチオピア"), "ZS": ("ZA", "South Africa", "南アフリカ"),
    "VT": ("IN", "India", "インド"), "AP": ("PK", "Pakistan", "パキスタン"),
    "S2": ("BD", "Bangladesh", "バングラデシュ"), "4R": ("LK", "Sri Lanka", "スリランカ"),
    "9N": ("NP", "Nepal", "ネパール"), "9V": ("SG", "Singapore", "シンガポール"),
    "9M": ("MY", "Malaysia", "マレーシア"), "HS": ("TH", "Thailand", "タイ"),
    "VN": ("VN", "Vietnam", "ベトナム"), "RP": ("PH", "Philippines", "フィリピン"),
    "PK": ("ID", "Indonesia", "インドネシア"), "XU": ("KH", "Cambodia", "カンボジア"),
    "RDPL": ("LA", "Laos", "ラオス"), "XY": ("MM", "Myanmar", "ミャンマー"),
    "V8": ("BN", "Brunei", "ブルネイ"), "JU": ("MN", "Mongolia", "モンゴル"),
    "P2": ("PG", "Papua New Guinea", "パプアニューギニア"), "DQ": ("FJ", "Fiji", "フィジー"),
    "PR": ("BR", "Brazil", "ブラジル"), "PP": ("BR", "Brazil", "ブラジル"),
    "PT": ("BR", "Brazil", "ブラジル"), "PS": ("BR", "Brazil", "ブラジル"),
    "XA": ("MX", "Mexico", "メキシコ"), "XB": ("MX", "Mexico", "メキシコ"),
    "XC": ("MX", "Mexico", "メキシコ"), "LV": ("AR", "Argentina", "アルゼンチン"),
    "CC": ("CL", "Chile", "チリ"), "HK": ("CO", "Colombia", "コロンビア"),
    "OB": ("PE", "Peru", "ペルー"), "VPB": ("BM", "Bermuda", "バミューダ"),
    "VQB": ("BM", "Bermuda", "バミューダ"), "VPC": ("KY", "Cayman Islands", "ケイマン諸島"),
    "P4": ("AW", "Aruba", "アルバ"), "T7": ("SM", "San Marino", "サンマリノ"),
}
_CN_SPECIAL = {"H": ("HK", "Hong Kong", "香港"), "K": ("HK", "Hong Kong", "香港"),
               "L": ("HK", "Hong Kong", "香港"), "M": ("MO", "Macau", "マカオ")}


def flag_emoji(cc: str) -> str:
    return "".join(chr(0x1F1E6 + ord(c) - ord("A")) for c in cc.upper()) if len(cc) == 2 else ""


def reg_country(reg: str):
    """登録記号 → (ISO2, 英語名, 日本語名) / None"""
    r = reg.upper().replace("-", "").replace(".", "").strip()
    if len(r) < 3:
        return None
    if r[0] == "B":
        rest = r[1:]
        if rest[:1] in _CN_SPECIAL:
            return _CN_SPECIAL[rest[:1]]
        if len(rest) == 5 and rest.isdigit():          # B-18901 等 5桁数字 = 台湾
            return ("TW", "Taiwan", "台湾")
        return _REG_PREFIX["B"]
    if r[0] == "N" and not r[1:2].isdigit():           # N + 数字 だけが米国
        return None
    for n in (4, 3, 2, 1):
        if r[:n] in _REG_PREFIX:
            return _REG_PREFIX[r[:n]]
    return None


def enrich(msg: dict) -> dict:
    fl = msg.get("flight", "")
    code = fl[:2].upper() if len(fl) >= 3 else ""
    if code in AIRLINES:
        msg["airline"] = AIRLINES[code]
    cat, en, ja = LABELS.get(msg.get("label", ""), ("other", "", ""))
    msg["label_cat"] = cat
    msg["label_desc"] = en
    msg["label_desc_ja"] = ja
    text = msg.get("text", "")
    if msg.get("label") == "SQ":
        gs = parse_squitter(text)
        if gs:
            msg.update(gs)
    else:
        pos = parse_position(text)
        if pos:
            msg["lat"], msg["lon"] = pos
    c = reg_country(msg.get("reg", ""))
    if c:
        msg["cc"], msg["country"], msg["country_ja"] = c
        msg["flag"] = flag_emoji(c[0])
    return msg


class AcarsDecoder:
    """
    pll_gains: ビット同期の引き込み強さを変えた複数スライサを並列に動かし、
    どれかで取れれば採用(同一ブロックは重複排除)。
    """

    def __init__(self, sample_rate: int = 16000,
                 on_message: Optional[Callable[[dict], None]] = None,
                 pll_gains=(0.6, 0.8)):
        fs = float(sample_rate)
        self.fs = fs
        self.on_message = on_message or (lambda m: None)
        self.bpf = _StreamFIR(_bandpass(fs, 600, 3000, int(fs / BAUD * 8) | 1))
        # 実測(test.wav+雑音)で最良: 12kHz以上=1800Hz, 8kHz台=2100Hz
        lp = 1800.0 if fs >= 12000 else 2100.0
        self.lpf = _StreamFIR(_lowpass(fs, lp, int(fs / BAUD * 6) | 1), dtype=np.complex128)
        self.n = 0
        self.w = 2 * np.pi * CENTER_HZ / fs
        self.last = 0j
        self.framers = [_Framer(fs, self._on_block, g) for g in pll_gains]
        self._recent = {}

    def feed(self, x: np.ndarray):
        x = self.bpf.process(np.asarray(x, dtype=np.float64))
        t = self.n + np.arange(len(x))
        self.n = (self.n + len(x)) % int(self.fs * 100)   # 1800Hz は 100秒で整数周期
        z = self.lpf.process(x * np.exp(-1j * self.w * t))
        prev = np.concatenate([[self.last], z[:-1]])
        self.last = z[-1] if len(z) else self.last
        d = np.angle(z * np.conj(prev))          # 瞬時周波数 (rad/sample)
        lvl = np.abs(z)
        for f in self.framers:
            f.process(d, lvl)

    def _on_block(self, blk: bytes, inv: int, lvl: float):
        fixed = _fix_block(blk)
        if fixed is None:
            return
        key = fixed
        now = time.time()
        # 並列スライサの重複を除去(同じ内容は 2秒以内なら1回だけ)
        for k in [k for k, ts in self._recent.items() if now - ts > 10]:
            del self._recent[k]
        if key in self._recent and now - self._recent[key] < 2.0:
            return
        self._recent[key] = now
        try:
            msg = parse_block(fixed)
        except Exception:
            return
        msg["time"] = int(now)
        msg["corrected"] = fixed != blk
        msg["level"] = round(20 * math.log10(max(lvl, 1e-9)), 1)
        try:
            enrich(msg)
        except Exception:
            pass
        self.on_message(msg)


# ---------------------------------------------------------------------------
# 単体実行
# ---------------------------------------------------------------------------
def _main():
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("--rate", type=int, default=16000)
    ap.add_argument("--wav")
    ap.add_argument("--device", help="ALSA取込デバイス。指定時は arecord を内部起動する")
    a = ap.parse_args()

    def out(m):
        sys.stdout.write(json.dumps(m, ensure_ascii=False) + "\n")
        sys.stdout.flush()

    if a.wav:
        import wave
        w = wave.open(a.wav)
        ch, sw, fs = w.getnchannels(), w.getsampwidth(), w.getframerate()
        raw = w.readframes(w.getnframes())
        if sw == 2:
            data = np.frombuffer(raw, dtype="<i2").astype(np.float64)
        elif sw == 1:
            data = (np.frombuffer(raw, dtype=np.uint8).astype(np.float64) - 128) * 256
        else:
            data = np.frombuffer(raw, dtype="<i4").astype(np.float64) / 65536
        data = data.reshape(-1, ch)
        for c in range(ch):
            dec = AcarsDecoder(fs, lambda m, c=c: out({**m, "chan": c}))
            for i in range(0, len(data), 4096):
                dec.feed(data[i:i + 4096, c])
        return

    dec = AcarsDecoder(a.rate, out)
    src = sys.stdin.buffer
    proc = None
    if a.device:
        import signal
        import subprocess
        # exec -a で名前を付け、api.py 側から pkill -f acarsrx_arecord で確実に止められるようにする
        proc = subprocess.Popen(
            ["bash", "-c", f'exec -a acarsrx_arecord arecord -q -D "$0" -f S16_LE -r {a.rate} -c 1 -t raw',
             a.device], stdout=subprocess.PIPE)
        src = proc.stdout

        def _term(*_):
            try:
                proc.kill()
            except Exception:
                pass
            sys.exit(0)
        signal.signal(signal.SIGTERM, _term)
        sys.stdout.write(json.dumps({"event": "started", "device": a.device, "rate": a.rate}) + "\n")
        sys.stdout.flush()
    chunk = int(a.rate * 0.1) * 2
    while True:
        b = src.read(chunk)
        if not b:
            break
        if len(b) % 2:
            b = b[:-1]
        dec.feed(np.frombuffer(b, dtype="<i2"))
    if proc is not None:
        sys.stdout.write(json.dumps({"event": "capture_ended", "rc": proc.wait()}) + "\n")
        sys.stdout.flush()


if __name__ == "__main__":
    _main()
'''
_ACARS_LOG_PATH = _HOME_DIR / "acars_log.jsonl"
_ACARS_DEFAULT_FREQ = 131_450_000
_acars_lock = threading.Lock()
_acars_proc: "subprocess.Popen | None" = None
_acars_msgs = _acars_deque(maxlen=300)
_acars_clients: list = []
_acars_clients_lock = threading.Lock()
_acars_state: dict = {"running": False, "freq": _ACARS_DEFAULT_FREQ, "device": "",
                      "started": 0, "count": 0, "error": ""}


def _acars_broadcast(d: dict):
    import json as _json
    payload = f"data: {_json.dumps(d, ensure_ascii=False)}\n\n".encode()
    with _acars_clients_lock:
        for q in list(_acars_clients):
            try:
                q.put_nowait(payload)
            except Exception:
                pass


def _write_acars_decoder_file():
    try:
        cur = _ACARS_DECODER_PATH.read_text(encoding="utf-8")
    except Exception:
        cur = ""
    if cur != _ACARS_DECODER_SRC:
        _atomic_write(str(_ACARS_DECODER_PATH), _ACARS_DECODER_SRC)


def _acars_reader(proc):
    import json as _json
    try:
        for line in proc.stdout:
            line = line.strip()
            if not line:
                continue
            try:
                m = _json.loads(line)
            except Exception:
                continue
            if "event" in m:
                if m["event"] == "capture_ended" and m.get("rc"):
                    _acars_state["error"] = f"arecord rc={m.get('rc')} (device busy?)"
                continue
            m["freq"] = _acars_state.get("freq", _ACARS_DEFAULT_FREQ)
            _acars_msgs.append(m)
            _acars_state["count"] = _acars_state.get("count", 0) + 1
            try:
                with open(str(_ACARS_LOG_PATH), "a", encoding="utf-8") as f:
                    f.write(_json.dumps(m, ensure_ascii=False) + "\n")
            except Exception:
                pass
            _acars_broadcast({"type": "acars", **m})
    except Exception as e:
        print(f"[acars] reader error: {e}")
    finally:
        with _acars_lock:
            if _acars_proc is proc:
                _acars_state["running"] = False
        _acars_broadcast({"type": "acars_status", **_acars_state})
        print(f"[acars] decoder exited rc={proc.poll()}")


def _acars_stop_internal():
    global _acars_proc
    with _acars_lock:
        p = _acars_proc
        _acars_proc = None
        _acars_state["running"] = False
    if p is not None and p.poll() is None:
        try:
            os.killpg(os.getpgid(p.pid), signal.SIGTERM)
            p.wait(timeout=2)
        except Exception:
            try: p.kill()
            except Exception: pass
    subprocess.run(["pkill", "-9", "-f", "acarsrx_arecord"], capture_output=True)


class AcarsStartRequest(BaseModel):
    freq_hz: int = _ACARS_DEFAULT_FREQ
    set_rig: bool = True          # リグを freq/AM/スケルチOFF に設定する
    device: str = ""              # 空 = FT8 と同じ取込デバイス


@app.post("/acars/start")
async def acars_start(req: AcarsStartRequest):
    """ACARS 受信開始。取込デバイスを専有するため FT8 デコード・SPK音声・自作APRS受信は止める。"""
    global _acars_proc, _ft8_decode_running
    _acars_stop_internal()
    # 取込デバイスを空ける
    _ft8_decode_running = False
    try: _mgr_sub.stop()
    except Exception: pass
    _kill_own_aprs_decoder()
    subprocess.run(["pkill", "-9", "-f", "ffmpeg -f alsa"], capture_output=True)
    time.sleep(0.3)
    if req.set_rig:
        for c in (f"F {int(req.freq_hz)}", "M AM 0", "L SQL 0"):
            try: rigctl_cmd(c)
            except Exception as e: print(f"[acars] rigctl {c!r}: {e}")
    _load_alsa_devices()
    dev = req.device or _mgr_sub._active_capture_dev()
    _write_acars_decoder_file()
    import sys as _sys
    log = open(str(_HOME_DIR / "acars_rx.log"), "ab")
    proc = subprocess.Popen([_sys.executable, str(_ACARS_DECODER_PATH), "--device", dev, "--rate", "48000"],
                            stdout=subprocess.PIPE, stderr=log, text=True, start_new_session=True)
    with _acars_lock:
        _acars_proc = proc
        _acars_state.update({"running": True, "freq": int(req.freq_hz), "device": dev,
                             "started": int(time.time()), "count": 0, "error": ""})
    threading.Thread(target=_acars_reader, args=(proc,), daemon=True).start()
    print(f"[acars] started pid={proc.pid} dev={dev} freq={req.freq_hz}")
    _acars_broadcast({"type": "acars_status", **_acars_state})
    return {**_acars_state}


@app.post("/acars/stop")
async def acars_stop():
    _acars_stop_internal()
    _acars_broadcast({"type": "acars_status", **_acars_state})
    return {**_acars_state}


@app.get("/acars/status")
async def acars_status():
    return {**_acars_state, "buffered": len(_acars_msgs)}


@app.get("/acars/messages")
async def acars_messages(limit: int = 200):
    return {"messages": list(_acars_msgs)[-max(1, min(limit, 300)):], **_acars_state}


@app.get("/acars/stream", dependencies=[])
async def acars_stream(request: Request):
    """ACARS 受信を SSE で配信する(type=acars / acars_status)。"""
    qkey = request.query_params.get("api_key", "")
    hkey = request.headers.get("X-API-Key", "")
    if API_KEY and not (hmac.compare_digest(qkey or "", API_KEY) or hmac.compare_digest(hkey or "", API_KEY)):
        raise HTTPException(status_code=403, detail="Forbidden")
    q: _queue.Queue = _queue.Queue(maxsize=64)
    with _acars_clients_lock:
        _acars_clients.append(q)

    async def _stream():
        import json as _json
        try:
            yield f"data: {_json.dumps({'type': 'acars_status', **_acars_state})}\n\n".encode()
            loop = asyncio.get_running_loop()
            while True:
                try:
                    msg = await loop.run_in_executor(None, lambda: q.get(timeout=20.0))
                    yield msg
                except _queue.Empty:
                    yield b": keepalive\n\n"
        except (asyncio.CancelledError, GeneratorExit, BrokenPipeError, ConnectionResetError):
            pass
        finally:
            with _acars_clients_lock:
                try: _acars_clients.remove(q)
                except ValueError: pass

    return StreamingResponse(_stream(), media_type="text/event-stream",
                             headers={"Cache-Control": "no-cache", "X-Accel-Buffering": "no"})


@app.get("/debug/fastapi_log")
def debug_fastapi_log(n: int = 80):
    """FastAPI サービスの直近ログを返す（FT4/FT8 TX診断用）。"""
    try:
        r = subprocess.run(
            ["journalctl", "-u", "fastapi", "-n", str(n), "--no-pager", "--output=short"],
            capture_output=True, text=True, timeout=10)
        return {"log": r.stdout or r.stderr or "(empty)"}
    except Exception as e:
        return {"error": str(e)}


@app.get("/debug/tx")
def debug_tx():
    """直近の audio_tx (ptt=0) の結果を返す — aplay が起動できたか/失敗理由を確認するためのデバッグ用"""
    return _last_tx_debug


@app.post("/debug/test_tx")
async def debug_test_tx(_: None = Depends(verify_key)):
    """Android を介さず Pi 単体で PTT + 700Hz トーン 2 秒再生。Pi→無線機の音声パスを確認するためのデバッグ用"""
    loop = asyncio.get_running_loop()

    def _play():
        import math, struct
        subprocess.run(["pkill", "-9", "aplay"],   capture_output=True)
        subprocess.run(["pkill", "-9", "ffmpeg"],  capture_output=True)
        time.sleep(0.3)

        rate, freq, dur = 8000, 700, 2
        samples = rate * dur
        data = bytearray()
        for i in range(samples):
            v = int(32767 * 0.8 * math.sin(2 * math.pi * freq * i / rate))
            data += struct.pack('<h', v)

        ptt_ok = bool(rigctl_cmd_priority("T 1"))
        time.sleep(0.3)

        proc = subprocess.Popen(
            ["aplay", "-D", _alsa_playback_dev, "-f", "S16_LE", "-r", str(rate), "-c", "1"],
            stdin=subprocess.PIPE, stderr=subprocess.PIPE
        )
        proc.stdin.write(bytes(data))
        proc.stdin.close()
        try:
            rc = proc.wait(timeout=6)
            err = proc.stderr.read(512).decode(errors="replace").strip()
        except subprocess.TimeoutExpired:
            proc.kill()
            rc, err = -1, "timeout"

        rigctl_cmd_priority("T 0")
        return {"ptt_ok": ptt_ok, "aplay_rc": rc, "aplay_err": err,
                "dev": _alsa_playback_dev, "note": "700Hz 2sec tone sent"}

    return await loop.run_in_executor(None, _play)


@app.get("/admin/setup_log")
async def admin_setup_log(lines: int = 60):
    """create_api.sh の実行ログ末尾を返す"""
    log_path = Path("/tmp/create_api.log")
    if not log_path.exists():
        return {"running": False, "log": ""}
    text = log_path.read_text(errors="replace")
    tail = "\n".join(text.splitlines()[-lines:])
    running = Path("/proc").exists() and any(
        "create_api" in Path(f"/proc/{p}/cmdline").read_text(errors="replace")
        for p in os.listdir("/proc") if p.isdigit()
        if Path(f"/proc/{p}/cmdline").exists()
    )
    return {"running": running, "log": tail}


_MFSK_BUILD_LOG = "/tmp/mfsk_build.log"
_CARGO_TOML = r"""
[package]
name        = "mfsk-decode"
version     = "0.18.0"
edition     = "2021"
publish     = false

[[bin]]
name = "mfsk-decode"
path = "src/main.rs"

[dependencies]
mfsk-core = { git = "https://github.com/jl1nie/mfsk-core", tag = "v0.18.0", package = "mfsk-core", features = ["fft-rustfft", "ft8", "ft4"] }
hound = "3"

[profile.release]
opt-level = 3
lto = true
codegen-units = 1
""".strip()

_MAIN_RS = r"""
use std::collections::HashSet;
use std::env;
use std::io::{self, Write};
use mfsk_core::ft8::Ft8;
use mfsk_core::ft4::Ft4;
use mfsk_core::decoder::{DecodeParams, Decoder, Depth, SlotInput};
fn main() {
    let args: Vec<String> = env::args().collect();
    let mut wav_path: Option<String> = None;
    let mut freq_min: f32 = 100.0;
    let mut freq_max: f32 = 3000.0;
    let mut is_ft4 = false;
    let mut depth: u8 = 1;
    let mut i = 1;
    while i < args.len() {
        match args[i].as_str() {
            "-c"|"--my-call" => { i+=2; }
            "-x"|"--dx-call" => { i+=2; }
            "--freq-min" => { freq_min = args.get(i+1).and_then(|s|s.parse().ok()).unwrap_or(100.0); i+=2; }
            "--freq-max" => { freq_max = args.get(i+1).and_then(|s|s.parse().ok()).unwrap_or(3000.0); i+=2; }
            "--depth"|"--sic-rounds" => { depth = args.get(i+1).and_then(|s|s.parse().ok()).unwrap_or(1); i+=2; }
            "-k"|"--known-call" => { i+=2; }
            "--ft4" => { is_ft4 = true; i+=1; }
            arg if !arg.starts_with('-') => { wav_path = Some(arg.to_string()); i+=1; }
            _ => { i+=1; }
        }
    }
    let wav_path = match wav_path {
        Some(p) => p,
        None => { eprintln!("Usage: mfsk-decode [--ft4] [--freq-min HZ] [--freq-max HZ] [--depth 1|2|3] <wav>"); std::process::exit(1); }
    };
    let audio = match load_wav_12khz(&wav_path) {
        Ok(a) => a,
        Err(e) => { eprintln!("[mfsk-decode] WAV load error: {}", e); std::process::exit(1); }
    };
    let d = match depth { 1 => Depth::Fast, 3 => Depth::Deep, _ => Depth::Normal };
    let slot = SlotInput::i16(&audio);
    let stdout = io::stdout();
    let mut seen: HashSet<String> = HashSet::new();
    if is_ft4 {
        let mut dec = Decoder::<Ft4>::new(DecodeParams::for_band((freq_min, freq_max)).depth(d));
        let result = dec.decode(&slot);
        for row in &result.rows {
            let decoded = &row.decoded;
            let text = decoded.text.clone();
            if !seen.insert(text.clone()) { continue; }
            let escaped = text.replace('\\', "\\\\").replace('"', "\\\"").replace('\n', "\\n").replace('\r', "\\r");
            let line = format!("{{\"freq\":{:.1},\"snr\":{:.1},\"dt\":{:.2},\"msg\":\"{}\"}}",
                decoded.freq_hz, decoded.snr_db, decoded.dt_sec, escaped);
            let mut out = stdout.lock(); writeln!(out, "{}", line).ok(); let _ = out.flush();
        }
    } else {
        let mut dec = Decoder::<Ft8>::new(DecodeParams::for_band((freq_min, freq_max)).depth(d));
        let result = dec.decode(&slot);
        for row in &result.rows {
            let decoded = &row.decoded;
            let text = decoded.text.clone();
            if !seen.insert(text.clone()) { continue; }
            let escaped = text.replace('\\', "\\\\").replace('"', "\\\"").replace('\n', "\\n").replace('\r', "\\r");
            let line = format!("{{\"freq\":{:.1},\"snr\":{:.1},\"dt\":{:.2},\"msg\":\"{}\"}}",
                decoded.freq_hz, decoded.snr_db, decoded.dt_sec, escaped);
            let mut out = stdout.lock(); writeln!(out, "{}", line).ok(); let _ = out.flush();
        }
    }
}
fn load_wav_12khz(path: &str) -> Result<Vec<i16>, Box<dyn std::error::Error>> {
    let mut reader = hound::WavReader::open(path)?;
    let spec = reader.spec();
    if spec.channels != 1 { return Err(format!("mono expected, got {} ch", spec.channels).into()); }
    if spec.sample_rate != 12000 { eprintln!("[mfsk-decode] warning: {} Hz", spec.sample_rate); }
    let samples: Vec<i16> = match (spec.sample_format, spec.bits_per_sample) {
        (hound::SampleFormat::Int, 16) => reader.samples::<i16>().map(|s| s.unwrap_or(0)).collect(),
        (hound::SampleFormat::Float, _) => reader.samples::<f32>().map(|s| (s.unwrap_or(0.0).clamp(-1.0, 1.0) * 32767.0) as i16).collect(),
        (hound::SampleFormat::Int, b) => { let scale = (1i64 << (b-1)) as f64; reader.samples::<i32>().map(|s| ((s.unwrap_or(0) as f64 / scale) * 32767.0) as i16).collect() }
    };
    Ok(samples)
}
""".strip()


def _mfsk_build_worker():
    import datetime as _dt
    log = open(_MFSK_BUILD_LOG, "w", buffering=1)
    def w(msg):
        ts = _dt.datetime.now().strftime("%H:%M:%S")
        log.write(f"[{ts}] {msg}\n")
        log.flush()
    try:
        w(T("mfsk-decode ビルド開始", "mfsk-decode build started"))
        cargo_env = str(_HOME_DIR / ".cargo" / "env")
        # Rust インストール確認
        cargo_bin = str(_HOME_DIR / ".cargo" / "bin" / "cargo")
        if not os.path.isfile(cargo_bin):
            w(T("Rust をインストール中 (10〜15分かかります)...", "Installing Rust (takes 10-15 min)..."))
            r = subprocess.run(
                ["sh", "-c",
                 "curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs"
                 " | sh -s -- -y --no-modify-path"],
                capture_output=True, text=True, timeout=900
            )
            w(r.stdout[-500:] if r.stdout else "")
            if r.returncode != 0:
                w(T("Rust インストール失敗: ", "Rust install failed: ") + f"{r.stderr[-300:]}")
                w(T("=== 失敗 ===", "=== FAILED ==="))
                return
            w(T("Rust インストール完了", "Rust installed"))

        # ソース展開 (Cargo.lock を削除して最新 mfsk-core を取得)
        src_dir = _HOME_DIR / "mfsk-decode" / "src"
        src_dir.mkdir(parents=True, exist_ok=True)
        (_HOME_DIR / "mfsk-decode" / "Cargo.toml").write_text(_CARGO_TOML)
        (src_dir / "main.rs").write_text(_MAIN_RS)
        lock_path = _HOME_DIR / "mfsk-decode" / "Cargo.lock"
        if lock_path.exists():
            lock_path.unlink()
            w(T("Cargo.lock 削除 (最新依存関係を取得)", "Removed Cargo.lock (fetching latest dependencies)"))
        w(T("ソース展開完了", "Sources written"))

        # ビルド
        # Pi はメモリ/CPU が限られるため並列度を 1 に固定する。rustfft 等のコンパイルで
        # rustc が OOM (signal 9) で落ちるのを防ぎ、ビルド中も全コアを使い切らず FastAPI が
        # 応答できるようにする(ビルド中のリクエストタイムアウト多発を緩和)。
        w(T("cargo build --release -j 1 (低優先度/nice) 開始 (初回は 15〜30 分かかります)...", "cargo build --release -j 1 (low priority/nice) started (first build takes 15-30 min)..."))
        env = os.environ.copy()
        env["PATH"] = str(_HOME_DIR / ".cargo" / "bin") + ":" + env.get("PATH", "")
        env["HOME"] = str(_HOME_DIR)
        env["CARGO_BUILD_JOBS"] = "1"
        # rustup default が未設定 / toolchain が壊れている場合に備えて再インストール
        r_ru = subprocess.run(
            "rustup default stable",
            shell=True,
            capture_output=True, text=True, timeout=600, env=env
        )
        w(f"rustup default stable: rc={r_ru.returncode}" +
          (f" {r_ru.stderr.strip()[:200]}" if r_ru.returncode != 0 else ""))
        r_inst = subprocess.run(
            "rustup toolchain install stable --no-self-update",
            shell=True,
            capture_output=True, text=True, timeout=900, env=env
        )
        w(f"rustup toolchain install stable: rc={r_inst.returncode}" +
          (f" {r_inst.stderr.strip()[:200]}" if r_inst.returncode != 0 else ""))
        # toolchain 破損(「missing manifest」/「not installed」)の自己修復。過去のビルドが
        # OOM / タイムアウトで中断すると toolchain が不完全になり、rustup install は「既にある」と
        # 判断して直さないため、toolchains を削除してクリーン再インストールする。
        import shutil as _sh
        _rustup_err = ((r_ru.stderr or "") + (r_inst.stderr or "")).lower()
        if (r_ru.returncode != 0 or r_inst.returncode != 0
                or "manifest" in _rustup_err or "not installed" in _rustup_err):
            w(T("toolchain が壊れている可能性 — stable を削除して再インストールします (数分)", "Toolchain may be broken — removing and reinstalling stable (a few minutes)"))
            try:
                _tc_dir = _HOME_DIR / ".rustup" / "toolchains"
                if _tc_dir.exists():
                    _sh.rmtree(_tc_dir)
                    w(T("~/.rustup/toolchains 削除", "Removed ~/.rustup/toolchains"))
            except Exception as _e:
                w(T("toolchains 削除で警告: ", "Warning while removing toolchains: ") + f"{_e}")
            r_re = subprocess.run(
                "rustup toolchain install stable --no-self-update",
                shell=True, capture_output=True, text=True, timeout=1200, env=env)
            w(T("stable 再インストール: ", "stable reinstall: ") + f"rc={r_re.returncode}" +
              (f" {r_re.stderr.strip()[:200]}" if r_re.returncode != 0 else ""))
            subprocess.run("rustup default stable", shell=True,
                           capture_output=True, text=True, timeout=300, env=env)
        # nice -n 19 で優先度を下げる(nice が無い環境でもビルドできるようフォールバック)。
        _nice = _sh.which("nice")
        _build_cmd = ([_nice, "-n", "19"] if _nice else []) + [cargo_bin, "build", "--release", "-j", "1"]
        proc = subprocess.Popen(
            _build_cmd,
            cwd=str(_HOME_DIR / "mfsk-decode"),
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            text=True, env=env
        )
        for line in proc.stdout:
            log.write(line)
            log.flush()
        proc.wait()
        if proc.returncode == 0:
            bin_path = _HOME_DIR / "mfsk-decode" / "target" / "release" / "mfsk-decode"
            # v4.24: record the mfsk-core tag this binary was really built from (/admin/version reports it)
            try:
                (_HOME_DIR / "mfsk-decode" / "BUILT_TAG").write_text(_mfsk_wanted_tag())
            except Exception as _e:
                w(f"BUILT_TAG: {_e}")
            w(T("ビルド完了: ", "Build complete: ") + f"{bin_path}")
            w(T("=== 完了 ===", "=== DONE ==="))
        else:
            w(T("ビルド失敗", "Build failed") + f" (returncode={proc.returncode})")
            w(T("=== 失敗 ===", "=== FAILED ==="))
    except Exception as e:
        log.write(f"[error] {e}\n" + T("=== 失敗 ===", "=== FAILED ===") + "\n")
    finally:
        log.close()


def _mfsk_wanted_tag() -> str:
    """mfsk-core tag this api.py builds (from _CARGO_TOML), e.g. "v0.18.0"."""
    for _line in _CARGO_TOML.splitlines():
        if "mfsk-core" in _line and 'tag = "' in _line:
            _s = _line.find('tag = "') + 7
            _e2 = _line.find('"', _s)
            if _e2 > _s:
                return _line[_s:_e2]
    return "?"


def _mfsk_built_tag() -> str:
    """v4.24: tag of the mfsk-decode binary actually on this Pi. Before v4.24 /admin/version reported the
    wanted tag even when the build had failed or not run. "not built" / "unknown" (built before v4.24)."""
    _bin = _HOME_DIR / "mfsk-decode" / "target" / "release" / "mfsk-decode"
    if not _bin.exists():
        return "not built"
    try:
        _t = (_HOME_DIR / "mfsk-decode" / "BUILT_TAG").read_text().strip()
        return _t or "unknown"
    except Exception:
        return "unknown"


@app.post("/admin/build_mfsk")
async def admin_build_mfsk(force: bool = False):
    """mfsk-decode をバックグラウンドでビルドする (初回 Update Pi 後に Android から呼ぶ)"""
    bin_path = _HOME_DIR / "mfsk-decode" / "target" / "release" / "mfsk-decode"
    if bin_path.exists() and not force:
        return {"status": "already_built", "path": str(bin_path)}
    if bin_path.exists() and force:
        try: bin_path.unlink()
        except Exception: pass
    threading.Thread(target=_mfsk_build_worker, daemon=False).start()
    return {"status": "building", "log": _MFSK_BUILD_LOG}


@app.get("/admin/mfsk_build_log")
async def admin_mfsk_build_log():
    """mfsk-decode ビルドログの末尾を返す"""
    log_path = Path(_MFSK_BUILD_LOG)
    if not log_path.exists():
        return {"status": "not_started", "log": ""}
    text = log_path.read_text(errors="replace")
    lines = text.splitlines()
    done = any(("=== 完了 ===" in l or "=== DONE ===" in l) for l in lines)
    failed = any(("=== 失敗 ===" in l or "=== FAILED ===" in l) for l in lines)
    status = "done" if done else ("failed" if failed else "building")
    return {"status": status, "log": "\n".join(lines[-40:])}


# ─── STM32-DVM (MMDVM modem board on the GPIO header) ─────────────────────────────────────────
# v4.50: relays the board's UART to the app. Receive monitor only: just GET_VERSION / GET_STATUS /
# SET_CONFIG / SET_MODE are passed on, so nothing here can key the transmitter.
# Added in API 5.00; an app that needs this gets 404 from an older api.py.
_DVM_ALLOWED = (0x00, 0x01, 0x02, 0x03)
_DVM_BAUDS = (115200, 230400, 460800, 500000)
_dvm_lock = threading.RLock()
_dvm: dict = {"ser": None, "q": None, "gen": 0, "port": "", "baud": 0}


def _dvm_model() -> str:
    try:
        return Path("/proc/device-tree/model").read_text(errors="replace").strip("\x00\n ")
    except Exception:
        return ""


def _dvm_port() -> str:
    """UART on GPIO14/15. On a Pi 5 /dev/serial0 is the separate debug connector, so use ttyAMA0 there."""
    env = os.environ.get("DVM_PORT", "")
    if env:
        return env
    return "/dev/ttyAMA0" if "Raspberry Pi 5" in _dvm_model() else "/dev/serial0"


def _dvm_console_on_uart(port: str) -> bool:
    """True when a login console is on the UART (it would talk to the modem)."""
    try:
        words = Path("/proc/cmdline").read_text().split()
    except Exception:
        return False
    names = {os.path.basename(port), os.path.basename(os.path.realpath(port))}
    return any(w.startswith("console=") and w[8:].split(",")[0] in names for w in words)


def _dvm_host_running() -> bool:
    try:
        return subprocess.run(["pgrep", "-xi", "mmdvmhost"], capture_output=True).returncode == 0
    except Exception:
        return False


def _dvm_problem(port: str):
    if not _HAS_SERIAL:
        return "no_pyserial", T("pyserial がありません", "pyserial is not installed")
    if not os.path.exists(port):
        return "uart_off", T(f"ラズパイの UART が無効です({port} がありません)", f"The Pi's UART is off ({port} not found)")
    if _dvm_console_on_uart(port):
        return "uart_off", T("ラズパイの UART をログインコンソールが使っています", "A login console is using the Pi's UART")
    if _dvm_host_running():
        return "busy", T("MMDVMHost が STM32-DVM を使っています。止めてから接続してください",
                         "MMDVMHost is using the STM32-DVM. Stop it first")
    return "", ""


def _dvm_close():
    with _dvm_lock:
        ser = _dvm["ser"]
        _dvm.update({"ser": None, "q": None, "gen": _dvm["gen"] + 1})
        if ser is not None:
            try:
                ser.write(bytes([0xE0, 4, 0x03, 0]))     # SET_MODE idle
                ser.flush()
            except Exception:
                pass
            try:
                ser.close()
            except Exception:
                pass


def _dvm_reader(ser, q, gen: int):
    while _dvm["gen"] == gen:
        try:
            b = ser.read(max(1, min(512, ser.in_waiting)))
        except Exception as e:
            if _dvm["gen"] == gen:
                print(f"[dvm] read: {e}", flush=True)
                _dvm_close()
            break
        if b:
            _dvv_feed(b)
            try:
                q.put_nowait(b)
            except _queue.Full:
                pass
    try:
        q.put_nowait(None)
    except _queue.Full:
        pass


@app.get("/dvm/status")
def dvm_status():
    port = _dvm_port()
    code, err = _dvm_problem(port)
    return {"ok": not code, "code": code, "error": err, "port": port, "open": _dvm["ser"] is not None,
            "baud": _dvm["baud"], "model": _dvm_model()}


@app.post("/dvm/open")
def dvm_open(baud: int = 115200, keep: bool = False):
    """Open the UART. keep=true only changes the speed of the port that is already open."""
    if baud not in _DVM_BAUDS:
        raise HTTPException(status_code=400, detail="baud")
    with _dvm_lock:
        if keep:
            if _dvm["ser"] is None:
                return {"ok": False, "code": "closed", "error": "not open"}
            _dvm["ser"].baudrate = baud
            _dvm["baud"] = baud
            return {"ok": True, "port": _dvm["port"], "baud": baud}
        _dvm_close()
        port = _dvm_port()
        code, err = _dvm_problem(port)
        if code:
            return {"ok": False, "code": code, "error": err, "port": port}
        try:
            ser = _serial.Serial(port, baud, timeout=0.1, write_timeout=1.0, exclusive=True)
        except Exception as e:
            return {"ok": False, "code": "open", "error": f"{port}: {e}", "port": port}
        q: _queue.Queue = _queue.Queue(maxsize=2000)
        gen = _dvm["gen"] + 1
        _dvm.update({"ser": ser, "q": q, "gen": gen, "port": port, "baud": baud})
        threading.Thread(target=_dvm_reader, args=(ser, q, gen), daemon=True).start()
        print(f"[dvm] open {port} @{baud}", flush=True)
        return {"ok": True, "port": port, "baud": baud}


@app.post("/dvm/write")
async def dvm_write(request: Request):
    """One short MMDVM frame (E0 len type ...)."""
    b = await request.body()
    if not (3 <= len(b) <= 255 and b[0] == 0xE0 and b[1] == len(b) and b[2] in _DVM_ALLOWED):
        raise HTTPException(status_code=400, detail="frame not allowed")

    def _w():
        with _dvm_lock:
            ser = _dvm["ser"]
            if ser is None:
                raise HTTPException(status_code=409, detail="not open")
            ser.write(b)
    await asyncio.get_running_loop().run_in_executor(None, _w)
    return {"ok": True}


@app.get("/dvm/stream")
async def dvm_stream():
    """Raw bytes from the modem. The port is closed when the app goes away."""
    q, gen = _dvm["q"], _dvm["gen"]
    if q is None:
        raise HTTPException(status_code=409, detail="not open")

    async def _stream():
        try:
            loop = asyncio.get_running_loop()
            while _dvm["gen"] == gen:
                try:
                    b = await loop.run_in_executor(None, lambda: q.get(timeout=1.0))
                except _queue.Empty:
                    yield b"\x00"           # keepalive: not a frame start, the app skips it
                    continue
                if b is None:
                    break
                yield b
        finally:
            if _dvm["gen"] == gen:
                _dvm_close()

    return StreamingResponse(_stream(), media_type="application/octet-stream",
                             headers={"Cache-Control": "no-cache", "X-Accel-Buffering": "no"})


@app.post("/dvm/close")
def dvm_close():
    _dvm_close()
    return {"ok": True}


@app.post("/dvm/uart_setup")
def dvm_uart_setup():
    """Turn the GPIO UART on and take the login console off it (raspi-config). Works after a reboot."""
    code = ("import subprocess,sys\n"
            "r=lambda *a: subprocess.run(['raspi-config','nonint',*a],capture_output=True,text=True)\n"
            "c=r('do_serial_cons','1'); h=r('do_serial_hw','0')\n"
            "if h.returncode: h=r('do_serial','2'); c=h\n"
            "sys.stdout.write((c.stderr+h.stderr)[-400:]); sys.exit(1 if (c.returncode or h.returncode) else 0)\n")
    try:
        r = subprocess.run(["sudo", "-n", "/usr/bin/python3", "-c", code], capture_output=True, text=True, timeout=60)
    except Exception as e:
        return {"ok": False, "error": str(e)}
    return {"ok": r.returncode == 0, "error": "" if r.returncode == 0 else (r.stdout + r.stderr)[-400:]}


# ─── DV voice: AMBE dongle (DVstick 30 / ThumbDV, DVSI AMBE-3000) on the Pi's USB ─────────────────
# v4.50: the voice frames the STM32-DVM receives are turned into 8 kHz PCM for the app. Receive only.
# The dongle is never searched for by writing to serial ports (that could reach a rig's CAT port):
# the user picks it, and a port that another program holds is refused.
_DVV_BAUDS = (460800, 230400)
_DVV_RATE_DSTAR = bytes.fromhex("013007634000000000000048")      # AMBE+ 2400 + 1200 FEC
_DVV_RATE_DMR = bytes.fromhex("043107542400000000006F48")        # AMBE+2 2450 + 1150 FEC (DMR, C4FM DN)
_DVV_FRAME = 320                                                 # bytes of PCM per 20 ms


def _dvv_bits(b: bytes) -> list:
    return [(x >> (7 - i)) & 1 for x in b for i in range(8)]


def _dvv_pack(bits) -> bytes:
    return bytes(sum(b << (7 - i) for i, b in enumerate(bits[k:k + 8])) for k in range(0, len(bits), 8))


def _dvv_golay23(d: int) -> int:
    """(23,12) Golay code word, data in the upper 12 bits (generator 0xC75)."""
    r = d << 11
    for i in range(22, 10, -1):
        if r & (1 << i):
            r ^= 0xC75 << (i - 11)
    return (d << 11) | r


# positions of the A (24), B (23) and C (25) bits in a 72-bit AMBE+2 frame as DMR sends it
_dvv_pos = [r + 4 * k for r in range(4) for k in range(18)]
_DVV_A, _DVV_B, _DVV_C = _dvv_pos[:24], _dvv_pos[24:47], _dvv_pos[47:]


def _dvv_pn9(n: int) -> list:
    b = [1, 0, 0, 1, 0, 0, 1, 1, 1]
    while len(b) < n:
        b.append(b[-9] ^ b[-5])
    return b[:n]


_DVV_WHITE = _dvv_pn9(104)


def _dvv_dmr_frames(burst: bytes) -> list:
    """The three 9-byte AMBE frames of a 33-byte DMR voice burst (the 48 middle bits are sync / signalling)."""
    b = _dvv_bits(burst)
    v = b[:108] + b[156:264]
    return [_dvv_pack(v[i:i + 72]) for i in (0, 72, 144)]


def _dvv_dn_frame(vch: bytes) -> bytes:
    """One 13-byte C4FM V/D mode 2 voice channel, rebuilt as the 9-byte frame the vocoder takes."""
    r = _dvv_bits(vch)
    d = [r[(i % 26) * 4 + i // 26] ^ _DVV_WHITE[i] for i in range(104)]
    v = [1 if d[3 * i] + d[3 * i + 1] + d[3 * i + 2] >= 2 else 0 for i in range(27)] + d[81:103]    # 49 voice bits
    a = int("".join(map(str, v[:12])), 2)
    b = int("".join(map(str, v[12:24])), 2)
    ga = _dvv_golay23(a)
    ga = (ga << 1) | (bin(ga).count("1") & 1)
    p, mask = 16 * a, 0                       # the B word is scrambled with a sequence seeded by A
    for _ in range(23):
        p = (173 * p + 13849) & 0xFFFF
        mask = (mask << 1) | (p >> 15)
    gb = _dvv_golay23(b) ^ mask
    out = [0] * 72
    for i, q in enumerate(_DVV_A):
        out[q] = (ga >> (23 - i)) & 1
    for i, q in enumerate(_DVV_B):
        out[q] = (gb >> (22 - i)) & 1
    for i, q in enumerate(_DVV_C):
        out[q] = v[24 + i]
    return _dvv_pack(out)


def _dvv_crc16(b: bytes) -> int:
    r = 0
    for x in b:
        r ^= x << 8
        for _ in range(8):
            r = ((r << 1) ^ 0x1021) & 0xFFFF if r & 0x8000 else (r << 1) & 0xFFFF
    return r ^ 0xFFFF


def _dvv_fich(c: bytes):
    """(FI, DT) from the 25-byte FICH of a C4FM frame, or None when its CRC does not match."""
    bits = _dvv_bits(c)
    inf = 1 << 20
    m = [0] + [inf] * 15
    hist = []
    for k in range(100):
        p = (k % 5) * 40 + (k // 5) * 2
        r1, r2 = bits[p], bits[p + 1]
        nm, fr = [inf] * 16, [0] * 16
        for s in range(16):
            if m[s] >= inf:
                continue
            d1, d2, d3, d4 = s >> 3, (s >> 2) & 1, (s >> 1) & 1, s & 1
            for d in (0, 1):
                cost = m[s] + ((d ^ d3 ^ d4) ^ r1) + ((d ^ d1 ^ d2 ^ d4) ^ r2)
                t = (d << 3) | (s >> 1)
                if cost < nm[t]:
                    nm[t], fr[t] = cost, s
        m = nm
        hist.append(fr)
    s = m.index(min(m))
    out = [0] * 100
    for k in range(99, -1, -1):
        out[k] = s >> 3
        s = hist[k][s]
    f = _dvv_pack([out[w * 24 + i] for w in range(4) for i in range(12)])
    if _dvv_crc16(f[:4]) != (f[4] << 8 | f[5]):
        return None
    return f[0] >> 6, f[2] & 3


class _DvVoice:
    """Drives the dongle: AMBE frames in, PCM out to every listener."""

    def __init__(self, port: str):
        self.port, self.product, self.error, self.note = port, "", "", ""
        self.frames = 0
        self.q: _queue.Queue = _queue.Queue(maxsize=250)
        self.clients: list = []
        self.lock = threading.Lock()
        self.slots = threading.Semaphore(3)          # frames in the chip at one time
        self.ctl: _queue.Queue = _queue.Queue()
        self.run = True
        self.rate = b""
        self.acc = b""
        self.ysf_dt = 2
        self.ser = None
        for baud in _DVV_BAUDS:
            ser = _serial.Serial(port, baud, timeout=0.05, write_timeout=1.0, exclusive=True)
            try:
                if self._reset(ser):
                    self.ser = ser
                    break
            except Exception:
                ser.close()
                raise
            ser.close()
        if self.ser is None:
            raise RuntimeError(T("AMBE チップの応答がありません(選んだ機器が DVstick 30 か確かめてください)",
                                 "No answer from an AMBE chip (is the chosen device the DVstick 30?)"))
        threading.Thread(target=self._reader, daemon=True).start()
        threading.Thread(target=self._writer, daemon=True).start()

    # packets: 0x61, length (2 bytes, without the first 4), type (0 control, 1 channel, 2 speech), fields
    @staticmethod
    def _pkt(typ: int, body: bytes, parity: bool = False) -> bytes:
        if not parity:
            return b"\x61" + struct.pack(">HB", len(body), typ) + body
        p = struct.pack(">HB", len(body) + 2, typ) + body + b"\x2F"
        x = 0
        for c in p:
            x ^= c
        return b"\x61" + p + bytes([x])

    @staticmethod
    def _read_pkt(ser, wait: float):
        """(type, fields) or None after [wait] seconds."""
        end = time.monotonic() + wait
        buf = b""
        while time.monotonic() < end:
            need = 4 if len(buf) < 4 else 4 + (buf[1] << 8 | buf[2])
            buf += ser.read(max(1, need - len(buf)))
            while buf and (buf[0] != 0x61 or (len(buf) > 1 and buf[1] > 2)):
                buf = buf[1:]
            if len(buf) >= 4 and len(buf) >= 4 + (buf[1] << 8 | buf[2]):
                return buf[3], buf[4:]
        return None

    def _reset(self, ser) -> bool:
        ser.reset_input_buffer()
        ser.write(bytes(350))                        # ends a packet the chip may still be waiting for
        ser.write(self._pkt(0, b"\x33", True))
        for _ in range(4):
            r = self._read_pkt(ser, 0.8)
            if r is None:
                return False
            if r[0] == 0 and r[1][:1] == b"\x39":
                break
        else:
            return False
        ser.write(self._pkt(0, b"\x3F\x00", True))   # no parity from here on
        r = self._read_pkt(ser, 0.5)
        if r is None or r[1][:2] != b"\x3F\x00":
            return False
        ser.write(self._pkt(0, b"\x30"))
        r = self._read_pkt(ser, 0.5)
        if r and r[1][:1] == b"\x30":
            self.product = r[1][1:].split(b"\0")[0].decode("ascii", "replace")
        return self.product.startswith("AMBE")

    def _reader(self):
        while self.run:
            try:
                r = self._read_pkt(self.ser, 1.0)
            except Exception as e:
                if self.run:
                    self.error = str(e)
                    print(f"[dvv] {e}", flush=True)
                    threading.Thread(target=_dvv_stop, args=(self,), daemon=True).start()
                break
            if r is None:
                continue
            typ, body = r
            if typ == 2 and body[:1] == b"\x00" and len(body) >= 2 + _DVV_FRAME:
                self.slots.release()
                a = array.array("h", body[2:2 + _DVV_FRAME])      # the chip sends big endian
                if __import__("sys").byteorder == "little":
                    a.byteswap()
                self._out(a.tobytes())
            elif typ == 0:
                self.ctl.put(body)

    def _out(self, pcm: bytes):
        with self.lock:
            for c in self.clients:
                try:
                    c.put_nowait(pcm)
                except _queue.Full:
                    pass

    def _writer(self):
        while self.run:
            try:
                rate, frame = self.q.get(timeout=0.5)
            except _queue.Empty:
                continue
            try:
                if rate != self.rate:
                    while not self.ctl.empty():
                        self.ctl.get_nowait()
                    self.ser.write(self._pkt(0, b"\x0A" + rate))
                    r = self.ctl.get(timeout=0.5)
                    if r[:2] != b"\x0A\x00":
                        raise RuntimeError("rate refused")
                    self.rate = rate
                if not self.slots.acquire(timeout=0.2):
                    self.slots = threading.Semaphore(2)           # an answer got lost: start counting again
                self.ser.write(self._pkt(1, b"\x01\x48" + frame))
                self.frames += 1
            except _queue.Empty:
                self.error = "no answer to the rate setting"
            except Exception as e:
                if self.run:
                    self.error = str(e)

    def _put(self, rate: bytes, frame: bytes):
        try:
            self.q.put_nowait((rate, frame))
        except _queue.Full:
            pass

    def feed(self, b: bytes):
        """Bytes from the modem: picks the voice frames out."""
        self.acc += b
        while True:
            i = self.acc.find(b"\xE0")
            if i < 0:
                self.acc = b""
                return
            self.acc = self.acc[i:]
            if len(self.acc) < 3:
                return
            n = self.acc[1]
            if n < 3:
                self.acc = self.acc[1:]
                continue
            if len(self.acc) < n:
                return
            f, self.acc = self.acc[:n], self.acc[n:]
            t = f[2]
            if t == 0x11 and n >= 15:                                   # D-STAR
                self._put(_DVV_RATE_DSTAR, f[3:12])
            elif t in (0x18, 0x1A) and n >= 37 and not f[3] & 0x40:       # DMR voice burst
                for x in _dvv_dmr_frames(f[4:37]):
                    self._put(_DVV_RATE_DMR, x)
            elif t == 0x20 and n >= 124:                                # C4FM
                r = _dvv_fich(f[9:34])
                if r:
                    if r[0] != 1:
                        continue                                        # header / terminator: no voice
                    self.ysf_dt = r[1]
                pay = f[34:124]
                if self.ysf_dt == 2:
                    self.note = ""
                    for k in range(5):
                        self._put(_DVV_RATE_DMR, _dvv_dn_frame(pay[k * 18 + 5:k * 18 + 18]))
                elif self.ysf_dt == 0:
                    self.note = ""
                    for k in range(5):
                        self._put(_DVV_RATE_DMR, pay[k * 18 + 9:k * 18 + 18])
                elif self.ysf_dt == 3:
                    self.note = T("C4FM の VW モードは音声にできません(DN のみ)", "C4FM VW cannot be played (DN only)")

    def close(self):
        self.run = False
        with self.lock:
            for c in self.clients:
                try:
                    c.put_nowait(None)
                except _queue.Full:
                    pass
        time.sleep(0.1)
        try:
            self.ser.close()
        except Exception:
            pass


_dvv = None
_dvv_lock = threading.RLock()


def _dvv_stop(which=None):
    global _dvv
    with _dvv_lock:
        v = _dvv
        if v is None or (which is not None and v is not which):
            return
        _dvv = None
    v.close()


def _dvv_feed(b: bytes):
    v = _dvv
    if v is not None:
        try:
            v.feed(b)
        except Exception as e:
            v.error = str(e)


def _dvv_holder(dev: str) -> str:
    """Name of a program that has the serial port open ("" = free)."""
    real = os.path.realpath(dev)
    for p in glob.glob("/proc/[0-9]*/fd/*"):
        try:
            if os.path.realpath(p) == real:
                pid = p.split("/")[2]
                return Path(f"/proc/{pid}/comm").read_text().strip() or pid
        except OSError:
            continue
    return ""


@app.get("/dvm/voice/ports")
def dvv_ports():
    """USB serial devices to choose the dongle from."""
    out = []
    for p in sorted(glob.glob("/dev/serial/by-id/*")):
        out.append({"port": p, "name": os.path.basename(p), "dev": os.path.basename(os.path.realpath(p)),
                    "used_by": _dvv_holder(p)})
    return {"ports": out, "active": _dvv.port if _dvv else ""}


@app.get("/dvm/voice/status")
def dvv_status():
    v = _dvv
    if v is None:
        return {"ok": False}
    return {"ok": True, "port": v.port, "product": v.product, "frames": v.frames, "error": v.error, "note": v.note}


@app.post("/dvm/voice/start")
def dvv_start(port: str):
    global _dvv
    if not (re.fullmatch(r"/dev/serial/by-id/[A-Za-z0-9_.:+-]+", port) or port == os.environ.get("DVV_PORT")):
        raise HTTPException(status_code=400, detail="port")
    if not _HAS_SERIAL:
        return {"ok": False, "code": "no_pyserial", "error": "pyserial"}
    with _dvv_lock:
        if _dvv is not None and _dvv.port == port and not _dvv.error:
            return {"ok": True, "port": port, "product": _dvv.product}
        _dvv_stop()
        if not os.path.exists(port):
            return {"ok": False, "code": "missing", "error": T("DVstick が見つかりません", "The DVstick is not connected")}
        used = _dvv_holder(port)
        if used:
            return {"ok": False, "code": "busy", "error": T(f"{used} が使っています", f"In use by {used}")}
        try:
            v = _DvVoice(port)
        except Exception as e:
            return {"ok": False, "code": "open", "error": str(e)}
        _dvv = v
    print(f"[dvv] {v.product} on {port}", flush=True)
    return {"ok": True, "port": port, "product": v.product}


@app.post("/dvm/voice/stop")
def dvv_stop():
    _dvv_stop()
    return {"ok": True}


@app.get("/dvm/voice/stream")
async def dvv_stream():
    """Raw PCM, 8000 Hz mono s16le, only while somebody talks (one silent sample a second otherwise)."""
    v = _dvv
    if v is None:
        raise HTTPException(status_code=409, detail="not started")
    c: _queue.Queue = _queue.Queue(maxsize=100)
    with v.lock:
        v.clients.append(c)

    async def _stream():
        try:
            loop = asyncio.get_running_loop()
            while v.run:
                try:
                    b = await loop.run_in_executor(None, lambda: c.get(timeout=1.0))
                except _queue.Empty:
                    yield b"\0\0"
                    continue
                if b is None:
                    break
                yield b
        finally:
            with v.lock:
                if c in v.clients:
                    v.clients.remove(c)
                last = not v.clients
            if last:
                threading.Thread(target=_dvv_stop, args=(v,), daemon=True).start()

    return StreamingResponse(_stream(), media_type="application/octet-stream",
                             headers={"Cache-Control": "no-cache", "X-Accel-Buffering": "no"})


@app.post("/admin/reboot")
async def admin_reboot():
    """ラズパイを再起動する"""
    # start_new_session=True でデタッチ: FastAPI が _restart() で kill されても reboot は実行される
    subprocess.Popen(
        ["bash", "-c", "sleep 2 && sudo -n /bin/systemctl reboot"],
        start_new_session=True,
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )
    return {"ok": True}


@app.post("/admin/set_api_key")
async def admin_set_api_key(request: Request):
    """API キーを設定して FastAPI を再起動する。
    API_KEY 未設定時は認証不要（WireGuard 初回セットアップ用）。
    設定済みの場合は X-API-Key ヘッダーによる認証が必要。"""
    hkey = request.headers.get("X-API-Key", "")
    if API_KEY and not hmac.compare_digest(hkey or "", API_KEY):
        raise HTTPException(status_code=403, detail="Invalid API key")
    body = await request.json()
    new_key = (body.get("new_key") or "").strip()
    if not new_key:
        raise HTTPException(status_code=400, detail="new_key is required")
    import re as _re
    if not _re.match(r'^[^\s]{4,256}$', new_key):
        raise HTTPException(status_code=400, detail=f"Invalid key format (len={len(new_key)}): must be 4-256 non-whitespace chars")

    # .env に API_KEY を直接書き込む（sudo 不要 — ユーザーホーム内）
    env_path = _HOME_DIR / "fastapi" / ".env"
    try:
        env_path.parent.mkdir(parents=True, exist_ok=True)
        lines = env_path.read_text().splitlines() if env_path.exists() else []
        lines = [l for l in lines if not l.startswith("API_KEY=")]
        if new_key:
            lines.append(f"API_KEY={new_key}")
        env_path.write_text("\n".join(lines) + "\n")
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Failed to write .env: {e}")

    # systemd drop-in で EnvironmentFile を登録（未設定の場合のみ）
    for svc in ("fastapi", "fastapi-audio"):
        drop_dir = Path(f"/etc/systemd/system/{svc}.service.d")
        drop_file = drop_dir / "env.conf"
        if not drop_file.exists():
            subprocess.run(["sudo", "-n", "mkdir", "-p", str(drop_dir)], capture_output=True)
            content = f"[Service]\nEnvironmentFile=-{env_path}\n"
            subprocess.run(["sudo", "-n", "tee", str(drop_file)],
                           input=content.encode(), capture_output=True)
    subprocess.run(["sudo", "-n", "systemctl", "daemon-reload"], capture_output=True, timeout=10)

    # サービス再起動（/admin/update と同じ nohup フォールバック方式）
    def _restart_for_key():
        import time as _t
        _t.sleep(0.3)
        for svc in ("fastapi-audio", "fastapi"):
            r = subprocess.run(["sudo", "-n", "systemctl", "restart", svc],
                               capture_output=True, timeout=15)
            if r.returncode != 0:
                print(f"[set_api_key] sudo -n restart {svc} failed: {r.stderr.strip()}", flush=True)
        # sudo 失敗時は SIGTERM で自プロセスを終了し systemd に再起動させる
        _t.sleep(0.5)
        if not subprocess.run(["pgrep", "-f", "uvicorn api"], capture_output=True).stdout:
            return  # already restarting
        # fastapi-audio は別プロセスなので pkill で終了
        subprocess.run(["pkill", "-TERM", "-f", "uvicorn.*50000"], capture_output=True)
        _t.sleep(1)
        os.kill(os.getpid(), signal.SIGTERM)

    threading.Thread(target=_restart_for_key, daemon=True).start()
    return {"ok": True}


@app.post("/admin/install_hamlib")
async def admin_install_hamlib(request: Request):
    """install_hamlib.sh を受け取りバックグラウンドで実行する"""
    content = await request.body()
    if not content:
        raise HTTPException(status_code=400, detail="Empty body")
    script_path = _HOME_DIR / "install_hamlib.sh"
    try:
        script_path.write_bytes(content)
        script_path.chmod(0o755)
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Write failed: {e}")
    log_path = "/tmp/hamlib_build.log"
    open(log_path, "w").close()
    subprocess.Popen(
        ["bash", str(script_path)],
        stdout=open(log_path, "w"),
        stderr=subprocess.STDOUT,
        cwd=str(_HOME_DIR),
        start_new_session=True,
        env={**os.environ, "WRC_LANG": _ui_lang},   # v4.21: スクリプトの表示言語をアプリに合わせる
    )
    return {"status": "ok", "message": f"Hamlib install running, log: {log_path}"}


@app.get("/admin/hamlib_log")
async def admin_hamlib_log(lines: int = 60):
    """Hamlib ビルドログの末尾を返す"""
    log_path = Path("/tmp/hamlib_build.log")
    if not log_path.exists():
        return {"log": "(no log yet)"}
    text = log_path.read_text(errors="replace")
    tail = "\n".join(text.splitlines()[-lines:])
    running = Path("/proc").exists() and any(
        "install_hamlib" in Path(f"/proc/{p}/cmdline").read_text(errors="replace")
        for p in os.listdir("/proc") if p.isdigit()
        if Path(f"/proc/{p}/cmdline").exists()
    )
    return {"running": running, "log": tail}

@app.get("/admin/version")
async def admin_version():
    _local = Path.home() / ".local" / "bin" / "rigctld"
    _bin = str(_local) if _local.exists() else "rigctld"
    try:
        _r = subprocess.run([_bin, "--version"], capture_output=True, text=True, timeout=3)
        _rigctld = _r.stdout.strip().splitlines()[0] if _r.returncode == 0 else "unknown"
    except Exception as _e:
        _rigctld = str(_e)
    # v4.24: the version actually built on this Pi (was: the tag written in this api.py)
    try:
        _mfsk_ver = _mfsk_built_tag()
    except Exception:
        _mfsk_ver = "?"
    return {"api_version": API_VERSION, "rigctld": _rigctld, "mfsk_version": _mfsk_ver,
            "mfsk_wanted": _mfsk_wanted_tag()}

# ─── RTTY FSK TX via DTR/RTS (FT-991A Data COMポート) ─────────────────────────
# DTR: High=Mark, Low=Space (FSK信号)
# RTS: High=PTT ON
_rtty_tx_lock = threading.Lock()

_ITA2_LTRS = [
    ' ', 'E', '\n', 'A', ' ', 'S', 'I', 'U',
    '\r', 'D', 'R', 'J', 'N', 'F', 'C', 'K',
    'T', 'Z', 'L', 'W', 'H', 'Y', 'P', 'Q',
    'O', 'B', 'G', ' ', 'M', 'X', 'V', ' '
]
_ITA2_FIGS = [
    ' ', '3', '\n', '-', ' ', ' ', '8', '7',
    '\r', '$', '4', "'", ',', '!', ':', '(',
    '5', '"', ')', '2', '#', '6', '0', '1',
    '9', '?', '&', ' ', '.', '/', ';', ' '
]
_ITA2_RESERVED = frozenset({0, 2, 4, 8, 27, 31})
_ITA2_LTRS_SHIFT = 31
_ITA2_FIGS_SHIFT = 27


def _rtty_text_to_codes(text: str) -> list:
    codes = [_ITA2_LTRS_SHIFT]
    in_figs = False
    for c in text.upper():
        if c == ' ':  codes.append(4); in_figs = False; continue
        if c == '\n': codes.append(2); in_figs = False; continue
        if c == '\r': codes.append(8); in_figs = False; continue
        code = -1; need_figs = False
        for i, ch in enumerate(_ITA2_LTRS):
            if i not in _ITA2_RESERVED and ch == c:
                code = i; break
        if code < 0:
            for i, ch in enumerate(_ITA2_FIGS):
                if i not in _ITA2_RESERVED and ch == c:
                    code = i; need_figs = True; break
        if code < 0:
            continue
        if need_figs and not in_figs:
            codes.append(_ITA2_FIGS_SHIFT); in_figs = True
        elif not need_figs and in_figs:
            codes.append(_ITA2_LTRS_SHIFT); in_figs = False
        codes.append(code)
    return codes


def _rtty_fsk_send(port_name: str, text: str, baud: float = 45.45, fsk_pin: str = "DTR"):
    """fsk_pin="DTR": FSK=DTR, PTT=RTS  /  fsk_pin="RTS": FSK=RTS, PTT=DTR"""
    if not _HAS_SERIAL:
        raise RuntimeError("pyserial not installed")
    bit_sec = 1.0 / baud
    use_dtr = fsk_pin.upper() != "RTS"  # True → DTR=FSK, RTS=PTT

    ser = _serial.Serial()
    ser.port     = port_name
    ser.baudrate = 4800
    ser.dtr      = use_dtr      # Mark idle on FSK pin before open
    ser.rts      = not use_dtr  # Mark idle on FSK pin if RTS mode
    ser.open()
    try:
        time.sleep(0.05)
        if use_dtr:
            ser.rts = True
        else:
            ser.dtr = True
        time.sleep(0.3)   # TX settle

        def set_fsk(mark: bool):
            if use_dtr:
                ser.dtr = mark
            else:
                ser.rts = mark

        def send_bit(mark: bool, duration: float):
            t_end = time.perf_counter() + duration
            set_fsk(mark)
            slack = t_end - time.perf_counter() - 0.001
            if slack > 0:
                time.sleep(slack)
            while time.perf_counter() < t_end:
                pass

        def send_code(code: int):
            send_bit(False, bit_sec)           # start bit (Space)
            for b in range(5):
                send_bit(bool((code >> b) & 1), bit_sec)
            # 1.5 stop bits (Mark)
            t_end = time.perf_counter() + bit_sec * 1.5
            set_fsk(True)
            slack = bit_sec * 1.5 - 0.001
            if slack > 0:
                time.sleep(slack)
            while time.perf_counter() < t_end:
                pass

        set_fsk(True)
        time.sleep(bit_sec * 3)   # leading mark idle

        for code in _rtty_text_to_codes(text):
            send_code(code)

        time.sleep(bit_sec * 10)  # trailing mark idle (~220ms at 45.45 baud)

    finally:
        if use_dtr:
            ser.rts = False
            ser.dtr = True
        else:
            ser.dtr = False
            ser.rts = True
        ser.close()


@app.post("/radio/rtty_fsk_tx")
async def rtty_fsk_tx(port: str = Form(...), text: str = Form(...),
                       baud: float = Form(45.45), fsk_pin: str = Form("DTR")):
    """RTTY FSK送信。fsk_pin: DTR(FSK=DTR,PTT=RTS) / RTS(FSK=RTS,PTT=DTR)"""
    if not _HAS_SERIAL:
        raise HTTPException(status_code=501, detail="pyserial not available")
    if not text:
        raise HTTPException(status_code=400, detail="empty text")
    if fsk_pin.upper() not in ("DTR", "RTS"):
        raise HTTPException(status_code=400, detail="fsk_pin must be DTR or RTS")
    # /devices reports bare names ("ttyACM0"); pyserial needs a full path.
    # パストラバーサル対策: /dev/ 配下の正当なデバイス名のみ許可する
    port = f"/dev/{_validate_dev_name(port, 'port')}"
    if not os.path.exists(port):
        raise HTTPException(status_code=400,
                            detail=f"serial port {port} not found "
                                   f"(available: {', '.join(sorted(os.path.basename(p) for p in glob.glob('/dev/ttyUSB*') + glob.glob('/dev/ttyACM*'))) or 'none'})")
    if not _rtty_tx_lock.acquire(blocking=False):
        raise HTTPException(status_code=409, detail="RTTY TX busy")
    try:
        await asyncio.get_event_loop().run_in_executor(
            None, _rtty_fsk_send, port, text, baud, fsk_pin.upper())
        return {"status": "ok"}
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))
    finally:
        _rtty_tx_lock.release()


# ── 固定IP 設定（WireGuard セットアップより“先に”実行する）─────────────────
async def _apply_static_ip(static_ip: str, sudo_pass: str = "") -> dict:
    """iface の固定IPを設定する。実際のIP切替は約4秒後にデタッチして実行するので、HTTP応答が
    クライアントへ届いてから Pi が新IPへ移る。クライアントは応答の new_ip へ再接続してから
    本処理(pushApiPy / WireGuard / APIキー)を新IP上で実行する(セットアップ途中で切れない)。"""
    import shlex as _shlex, re as _re, tempfile as _tmp
    _sudo = (f"echo {_shlex.quote(sudo_pass)} | sudo -S -p ''" if sudo_pass else "sudo")

    async def _cap(cmd: str) -> str:
        p = await asyncio.create_subprocess_shell(
            cmd, stdout=asyncio.subprocess.PIPE, stderr=asyncio.subprocess.DEVNULL)
        o, _e = await p.communicate()
        return o.decode(errors="replace").strip()

    wlan_route = await _cap("ip route | grep default | grep 'dev wlan' | head -1")
    route = wlan_route or await _cap("ip route | grep default | head -1")
    gw_m = _re.search(r'via (\S+)', route)
    if_m = _re.search(r'dev (\S+)', route)
    gateway = gw_m.group(1) if gw_m else "192.168.1.1"
    iface = if_m.group(1) if if_m else "wlan0"
    cidr = await _cap(f"ip addr show {iface} | grep 'inet ' | awk '{{print $2}}' | head -1")
    pi_ip = cidr.split('/')[0] if '/' in cidr else cidr
    prefix = ("/" + cidr.split("/")[1]) if "/" in cidr else "/24"
    fixed_cidr = static_ip + prefix

    _nmcli_raw = await _cap("nmcli -t -f NAME,DEVICE connection show --active 2>&1")
    con_name = ""
    for _ln in _nmcli_raw.splitlines():
        if _ln.endswith(f":{iface}"):
            con_name = _ln[:-(len(iface) + 1)]
            break

    # new == old(現在IPをそのまま固定化)の場合、ライブ切替(ip addr del)を実行すると唯一のIPを
    # 削除してPiがオフラインになる。その場合は設定の永続化(nmcli manual / dhcpcd)だけ行い、
    # デタッチ切替はスキップする(接続を保ったまま“今のIPを固定IPにする”)。
    same_ip = (static_ip == pi_ip)
    if con_name:
        _modify = (
            "import subprocess\n"
            f"subprocess.run(['nmcli','connection','modify','{con_name}',"
            f"'ipv4.method','manual','ipv4.addresses','{fixed_cidr}',"
            f"'ipv4.gateway','{gateway}','ipv4.dns','1.1.1.1'], capture_output=True, text=True)\n"
        )
        _switch = (
            f"_sw=('sleep 4; ip addr add {fixed_cidr} dev {iface} 2>/dev/null; "
            f"ip route replace default via {gateway} dev {iface} 2>/dev/null; "
            f"sleep 6; ip addr del {cidr} dev {iface} 2>/dev/null')\n"
            "subprocess.Popen(['bash','-c',_sw], start_new_session=True)\n"
        )
        _script = _modify if same_ip else (_modify + _switch)
        method = "nmcli"
    else:
        _write = (
            "import re, pathlib, subprocess\n"
            "p = pathlib.Path('/etc/dhcpcd.conf')\n"
            "txt = p.read_text() if p.exists() else ''\n"
            f"txt = re.sub(r'\\ninterface {iface}(\\n[ \\t]+\\S.*)*', '', txt)\n"
            f"txt = txt.rstrip() + '\\ninterface {iface}\\nstatic ip_address={fixed_cidr}"
            f"\\nstatic routers={gateway}\\nstatic domain_name_servers=1.1.1.1\\n'\n"
            "p.write_text(txt)\n"
        )
        _restart = (
            "subprocess.Popen(['bash','-c','sleep 4 && (systemctl restart dhcpcd 2>/dev/null "
            "|| service dhcpcd restart 2>/dev/null || true)'], start_new_session=True)\n"
        )
        _script = _write if same_ip else (_write + _restart)
        method = "dhcpcd"

    with _tmp.NamedTemporaryFile(mode='w', suffix='.py', delete=False) as _f:
        _f.write(_script)
        _path = _f.name
    await _cap(f"{_sudo} python3 {_path}")
    return {"status": "ok", "method": method, "new_ip": static_ip, "old_ip": pi_ip,
            "unchanged": same_ip, "iface": iface, "gateway": gateway, "cidr": cidr}


@app.post("/network/set_static_ip")
async def network_set_static_ip(request: Request):
    """固定IPを先に設定する(約4秒後に新IPへ移行)。クライアントは応答の new_ip へ再接続してから
    WireGuard セットアップ本体を呼ぶ。これにより本処理は常に安定した新IP上で実行される。"""
    qkey = request.query_params.get("api_key", "")
    hkey = request.headers.get("X-API-Key", "")
    if API_KEY and not (hmac.compare_digest(qkey or "", API_KEY) or hmac.compare_digest(hkey or "", API_KEY)):
        raise HTTPException(status_code=403, detail="Forbidden")
    body = await request.json()
    static_ip = (body.get("static_ip") or "").strip()
    sudo_pass = (body.get("sudo_pass") or "").strip()
    if not static_ip:
        raise HTTPException(status_code=400, detail="static_ip is required")
    try:
        return await _apply_static_ip(static_ip, sudo_pass)
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"set_static_ip failed: {e}")


# ── WireGuard セットアップ ──────────────────────────────────────────────────

@app.post("/wireguard/setup")
async def wireguard_setup(request: Request):
    """WireGuard サーバーセットアップ（ストリーミング SSE）"""
    qkey = request.query_params.get("api_key", "")
    hkey = request.headers.get("X-API-Key", "")
    if API_KEY and not (hmac.compare_digest(qkey or "", API_KEY) or hmac.compare_digest(hkey or "", API_KEY)):
        raise HTTPException(status_code=403, detail="Forbidden")

    body = await request.json()
    ddns_domain = body.get("ddns_domain", "").strip().lower()
    # ユーザーがフルドメイン("xxx.duckdns.org")を入力しても動くように正規化する。
    # DuckDNS の update?domains= には“サブドメインのみ”を渡す必要があり、フルドメインだと KO になる。
    # また Endpoint 構築は "{ddns_domain}.duckdns.org" なので、ここで .duckdns.org を除去しておくと
    # 二重ドメイン(xxx.duckdns.org.duckdns.org)も防げる。前後の "http(s)://" や "/" も除去。
    ddns_domain = ddns_domain.replace("https://", "").replace("http://", "").strip("/")
    if ddns_domain.endswith(".duckdns.org"):
        ddns_domain = ddns_domain[: -len(".duckdns.org")]
    ddns_domain = ddns_domain.rstrip(".")
    ddns_token  = body.get("ddns_token", "").strip()
    static_ip   = body.get("static_ip", "").strip()   # 空文字 = IP固定スキップ
    setup_ufw   = body.get("setup_ufw", True)
    sudo_pass   = body.get("sudo_pass", "").strip()

    if not ddns_domain or not ddns_token:
        raise HTTPException(status_code=400, detail="ddns_domain and ddns_token are required")

    def _evt(msg_type: str, **kw) -> bytes:
        return ("data: " + _json.dumps({"type": msg_type, **kw}, ensure_ascii=False) + "\n\n").encode()

    async def _run(cmd: str):
        proc = await asyncio.create_subprocess_shell(
            cmd,
            stdout=asyncio.subprocess.PIPE,
            stderr=asyncio.subprocess.STDOUT,
        )
        async for raw in proc.stdout:
            line = raw.decode(errors="replace").rstrip()
            if line:
                yield _evt("log", msg=line)
        await proc.wait()

    async def _run_capture(cmd: str) -> str:
        proc = await asyncio.create_subprocess_shell(
            cmd, stdout=asyncio.subprocess.PIPE, stderr=asyncio.subprocess.DEVNULL
        )
        out, _ = await proc.communicate()
        return out.decode(errors="replace").strip()

    import shlex as _shlex
    _sudo = (f"echo {_shlex.quote(sudo_pass)} | sudo -S -p ''"
             if sudo_pass else "sudo")

    async def _stream():
        import re as _re
        try:
            # ── DuckDNS 事前検証（重い WireGuard 導入の前に必ず実行）────────────
            #   カメラ読み取りのミス(トークン誤読・ドメイン誤り)を早期に検知する。
            #   api.py は Pi 上で動くので、ここでの curl 送信元 = Pi のグローバル IP
            #   = DuckDNS に登録すべき正しい IP。ip= 空で現IPを自動採用する。
            #   応答が "OK" 以外(KO/空/タイムアウト)なら致命エラーとして中断し、
            #   クライアントは大きな警告を出してセットアップを進めない
            #   (error イベント = 既存の停止チャネル。kind=ddns で識別可能)。
            yield _evt("log", msg=T("=== DuckDNS ドメイン/トークンを事前検証 ===", "=== Verifying DuckDNS domain/token ==="))
            _dd_url = ("https://www.duckdns.org/update"
                       f"?domains={_shlex.quote(ddns_domain)}"
                       f"&token={_shlex.quote(ddns_token)}&ip=")
            _dd_res = (await _run_capture(
                f"curl -s --max-time 15 {_shlex.quote(_dd_url)}")).strip()
            if _dd_res != "OK":
                yield _evt("log",
                           msg=T("⚠ DuckDNS 検証失敗: 応答=", "⚠ DuckDNS check failed: response=") + f"'{_dd_res or T('(空応答/タイムアウト)', '(empty/timeout)')}'")
                yield _evt("error", kind="ddns",
                           msg=T(f"DuckDNS 更新に失敗しました（応答: {_dd_res or 'なし'}）。\n"
                                 f"ドメイン『{ddns_domain}』とトークンを確認してください。\n"
                                 "カメラ読み取りの誤りが原因のことが多いです。"
                                 "セットアップを中止しました。",
                                 f"DuckDNS update failed (response: {_dd_res or 'none'}).\n"
                                 f"Check the domain \"{ddns_domain}\" and the token.\n"
                                 "This is often caused by a camera misread. "
                                 "Setup was aborted."))
                return
            yield _evt("log", msg=T(f"DuckDNS 検証 OK（{ddns_domain}.duckdns.org）", f"DuckDNS check OK ({ddns_domain}.duckdns.org)"))

            yield _evt("log", msg=T("=== Pi の IP/Gateway を自動検出 ===", "=== Detecting Pi IP/Gateway ==="))
            # wlan* を優先（複数 wlan / wg0 混在対策）
            wlan_route = await _run_capture(
                "ip route | grep default | grep 'dev wlan' | head -1")
            route = wlan_route if wlan_route else await _run_capture(
                "ip route | grep default | head -1")
            gw_m  = _re.search(r'via (\S+)', route)
            if_m  = _re.search(r'dev (\S+)', route)
            gateway = gw_m.group(1) if gw_m else "192.168.1.1"
            iface   = if_m.group(1) if if_m else "wlan0"
            cidr    = await _run_capture(
                f"ip addr show {iface} | grep 'inet ' | awk '{{print $2}}' | head -1")
            pi_ip   = cidr.split('/')[0] if '/' in cidr else cidr
            if not pi_ip:
                yield _evt("log", msg=T("⚠ IP 検出失敗 — デフォルト 192.168.1.60/24 を使用", "⚠ IP detection failed — using default 192.168.1.60/24"))
                pi_ip, cidr, gateway = "192.168.1.60", "192.168.1.60/24", "192.168.1.1"
            yield _evt("log", msg=f"IP: {pi_ip}  CIDR: {cidr}  Gateway: {gateway}  IF: {iface}")
            yield _evt("info", pi_ip=pi_ip, gateway=gateway, iface=iface)

            yield _evt("log", msg=T("=== WireGuard インストール ===", "=== Installing WireGuard ==="))
            async for msg in _run(f"{_sudo} apt-get install -y wireguard wireguard-tools iptables 2>&1"):
                yield msg

            yield _evt("log", msg=T("=== サーバー/クライアント鍵を生成 ===", "=== Generating server/client keys ==="))
            import os as _os, tempfile as _tmp
            key_dir = _os.path.expanduser("~/wgkeys")
            await _run_capture(f"mkdir -p {key_dir}/server {key_dir}/android1")
            srv_priv = await _run_capture(f"wg genkey | tee {key_dir}/server/privatekey")
            srv_pub  = await _run_capture(f"wg pubkey < {key_dir}/server/privatekey | tee {key_dir}/server/publickey")
            await _run_capture(f"chmod 600 {key_dir}/server/privatekey")
            cli_priv = await _run_capture(f"wg genkey | tee {key_dir}/android1/privatekey")
            cli_pub  = await _run_capture(f"wg pubkey < {key_dir}/android1/privatekey | tee {key_dir}/android1/publickey")
            await _run_capture(f"chmod 600 {key_dir}/android1/privatekey")
            yield _evt("log", msg=f"Server pub: {srv_pub}  Client pub: {cli_pub}")

            # iptables 絶対パスを取得（head -1 パイプを避けて確実に取得）
            _ipt = await _run_capture(
                "command -v iptables 2>/dev/null"
                " || command -v /usr/sbin/iptables 2>/dev/null"
                " || command -v /sbin/iptables 2>/dev/null"
                " || echo /usr/sbin/iptables")
            yield _evt("log", msg=f"iptables: {_ipt}")

            # wg0.conf + 起動 + cron を sudo python3 で一括実行（sudo cp/bash/wg-quick が不要）
            yield _evt("log", msg=T("=== wg0.conf 生成・WireGuard 起動・cron 設定 ===", "=== Creating wg0.conf, starting WireGuard, setting up cron ==="))
            wg0_full = (
                "[Interface]\n"
                "Address = 10.0.0.1/24\n"
                "ListenPort = 51820\n"
                f"PrivateKey = {srv_priv}\n\n"
                f"PostUp = {_ipt} -A FORWARD -i wg0 -j ACCEPT; {_ipt} -t nat -A POSTROUTING -o {iface} -j MASQUERADE\n"
                f"PostDown = {_ipt} -D FORWARD -i wg0 -j ACCEPT; {_ipt} -t nat -D POSTROUTING -o {iface} -j MASQUERADE\n\n"
                "[Peer]\n"
                f"PublicKey = {cli_pub}\n"
                "AllowedIPs = 10.0.0.2/32\n"
            )
            cron_content = (
                f"*/5 * * * * root curl -s "
                f"\"https://www.duckdns.org/update?domains={_shlex.quote(ddns_domain)}"
                f"&token={_shlex.quote(ddns_token)}&ip=\" > /dev/null 2>&1\n"
            )
            with _tmp.NamedTemporaryFile("w", suffix=".conf", delete=False) as _tf:
                _tf.write(wg0_full)
                _wg_conf_tmp = _tf.name
            with _tmp.NamedTemporaryFile("w", suffix=".cron", delete=False) as _tf:
                _tf.write(cron_content)
                _cron_tmp = _tf.name
            _wg_py = (
                "import pathlib, os, subprocess, shutil\n"
                "# wireguard-tools インストール確認\n"
                "import shutil as _sh\n"
                "if not _sh.which('wg-quick'):\n"
                "    print('wg-quick not found — apt install wireguard...')\n"
                "    ri = subprocess.run(\n"
                "        ['apt-get', 'install', '-y', 'wireguard'],\n"
                "        capture_output=True, text=True)\n"
                "    print('apt install rc:', ri.returncode, ri.stderr[-200:] if ri.stderr else '')\n"
                "else:\n"
                "    print('wg-quick: OK')\n"
                "# カーネルモジュールロード\n"
                "rm = subprocess.run(['modprobe', 'wireguard'], capture_output=True, text=True)\n"
                "print('modprobe wireguard rc:', rm.returncode,\n"
                "      rm.stderr.strip()[:120] if rm.stderr.strip() else 'OK')\n"
                "# iptables パス確認\n"
                "ipt = _sh.which('iptables') or _sh.which('/sbin/iptables') or _sh.which('/usr/sbin/iptables')\n"
                "print('iptables:', ipt or 'NOT FOUND')\n"
                "# wg0.conf\n"
                "d = pathlib.Path('/etc/wireguard')\n"
                "d.mkdir(parents=True, exist_ok=True)\n"
                "os.chmod(str(d), 0o700)\n"
                f"shutil.copy2('{_wg_conf_tmp}', '/etc/wireguard/wg0.conf')\n"
                "os.chmod('/etc/wireguard/wg0.conf', 0o600)\n"
                "print('wg0.conf: OK')\n"
                "# IP 転送\n"
                "try:\n"
                "    pathlib.Path('/proc/sys/net/ipv4/ip_forward').write_text('1')\n"
                "    pathlib.Path('/etc/sysctl.d/99-wireguard.conf').write_text('net.ipv4.ip_forward=1\\n')\n"
                "    print('ip_forward: OK')\n"
                "except Exception as e: print('ip_forward err:', e)\n"
                "# PATH を明示設定\n"
                "_full_path = '/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin'\n"
                "_env = dict(os.environ); _env['PATH'] = _full_path\n"
                "# 既存 wg0 を停止・削除\n"
                "subprocess.run(['systemctl', 'stop', 'wg-quick@wg0'], capture_output=True)\n"
                "subprocess.run(['ip', 'link', 'del', 'wg0'], capture_output=True)\n"
                "# ip + wg で直接セットアップ（wg-quick 不使用）\n"
                "r_add = subprocess.run(['ip', 'link', 'add', 'dev', 'wg0', 'type', 'wireguard'],\n"
                "    capture_output=True, text=True)\n"
                "print('ip link add wg0 rc:', r_add.returncode, r_add.stderr.strip()[:100])\n"
                "if r_add.returncode == 0:\n"
                "    # wg set: wg-quick 専用フィールド不要の直接設定\n"
                f"    r_set = subprocess.run(\n"
                f"        ['wg', 'set', 'wg0',\n"
                f"         'private-key', '{key_dir}/server/privatekey',\n"
                f"         'listen-port', '51820',\n"
                f"         'peer', '{cli_pub}', 'allowed-ips', '10.0.0.2/32'],\n"
                "        capture_output=True, text=True, env=_env)\n"
                "    print('wg set rc:', r_set.returncode, r_set.stderr.strip()[:100])\n"
                "    subprocess.run(['ip', 'addr', 'add', '10.0.0.1/24', 'dev', 'wg0'],\n"
                "        capture_output=True)\n"
                "    subprocess.run(['ip', 'link', 'set', 'up', 'dev', 'wg0'], capture_output=True)\n"
                "    print('wg0 up: OK')\n"
                "    # iptables NAT\n"
                f"    ipt_bin = '{_ipt}'\n"
                "    subprocess.run([ipt_bin, '-A', 'FORWARD', '-i', 'wg0', '-j', 'ACCEPT'],\n"
                "        capture_output=True, env=_env)\n"
                f"    subprocess.run([ipt_bin, '-t', 'nat', '-A', 'POSTROUTING', '-o', '{iface}', '-j', 'MASQUERADE'],\n"
                "        capture_output=True, env=_env)\n"
                "    print('iptables NAT: OK')\n"
                "    # 自動起動: wg-quick@wg0 を enable（起動は手動セットアップ済みなので不要）\n"
                "    subprocess.run(['systemctl', 'enable', 'wg-quick@wg0'], capture_output=True)\n"
                "    print('systemctl enable: OK')\n"
                "else:\n"
                "    print('[ERROR] ip link add wg0 failed')\n"
                "    jc = subprocess.run(\n"
                "        ['dmesg', '--level=err,warn', '--since', '1 minute ago'],\n"
                "        capture_output=True, text=True)\n"
                "    print(jc.stdout[-400:] if jc.stdout else '')\n"
                "# DuckDNS cron\n"
                f"shutil.copy2('{_cron_tmp}', '/etc/cron.d/duckdns')\n"
                "os.chmod('/etc/cron.d/duckdns', 0o644)\n"
                "print('duckdns cron: OK')\n"
                "# wg0 状態確認\n"
                "r3 = subprocess.run(['wg', 'show', 'wg0'], capture_output=True, text=True)\n"
                "print('=== wg show wg0 ===')\n"
                "print(r3.stdout.strip() or r3.stderr.strip() or '(no output)')\n"
                "r4 = subprocess.run(['ip', 'link', 'show', 'wg0'], capture_output=True, text=True)\n"
                "print('ip link:', r4.stdout.strip())\n"
            )
            with _tmp.NamedTemporaryFile("w", suffix=".py", delete=False) as _tf:
                _tf.write(_wg_py)
                _wg_py_path = _tf.name
            # sudo 権限チェック
            if sudo_pass:
                _sudo_chk = await _run_capture(
                    f"echo {_shlex.quote(sudo_pass)} | sudo -S -p '' true 2>&1")
                _sudo_ok = not _sudo_chk or (
                    "password" not in _sudo_chk.lower() and "sudo:" not in _sudo_chk.lower())
            else:
                # NOPASSWD チェック: apt-get は NOPASSWD リストに含まれるので -n で確認
                _sudo_chk = await _run_capture("sudo -n /usr/bin/apt-get --version 2>&1")
                _sudo_ok = not _sudo_chk or (
                    "password" not in _sudo_chk.lower() and "sudo:" not in _sudo_chk.lower())
            if not _sudo_ok:
                yield _evt("log", msg=T("[ERROR] sudo 認証失敗。Pi のパスワードを入力してください。", "[ERROR] sudo authentication failed. Enter the Pi password."))
                yield _evt("log", msg=T("（SETUP Pi を実施済みであれば空欄で OK のはずです）", "(If SETUP Pi has been run, leaving it blank should work.)"))
                yield _evt("error", msg=T("sudo 認証失敗。Pi のパスワードを入力してください。", "sudo authentication failed. Enter the Pi password."))
                return
            yield _evt("log", msg="sudo: OK")
            async for msg in _run(f"{_sudo} python3 {_wg_py_path}"): yield msg
            # sudo 不要の ip link で wg0 起動確認
            _wg_status = await _run_capture("ip link show wg0 2>&1")
            if _wg_status and "wg0" in _wg_status:
                yield _evt("log", msg=T("[OK] wg0 起動確認: ", "[OK] wg0 is up: ") + f"{_wg_status[:200]}")
            else:
                yield _evt("log", msg=T("[NG] wg0 未起動: ", "[NG] wg0 is not up: ") + f"{_wg_status[:200]}")

            # ── ufw 設定（オプション）──
            # ★ 旧版は「ufw が既に有効な場合のみルール追加」だったため未設定の Pi では
            #   何もせず FW が無効のままだった。本版では ufw 導入・有効化まで行う。
            #   許可方針: SSH(22)/WireGuard(51820)はどこからでも、アプリ各ポート
            #   (8000/50000/8443 tcp・8889 udp)は LAN + WireGuard サブネットのみ。
            #   8001(direwolf KISS)は localhost 内部用のため開放しない。
            if setup_ufw:
                yield _evt("log", msg=T("=== ufw ファイアウォール設定 ===", "=== Configuring ufw firewall ==="))
                _ufw_py = (
                    "import subprocess, re\n"
                    "# ufw 未導入なら導入\n"
                    "if subprocess.run(['which', 'ufw'], capture_output=True).returncode != 0:\n"
                    "    subprocess.run(['apt-get', 'install', '-y', 'ufw'], capture_output=True)\n"
                    "# LAN サブネットを default route から導出 (例: 192.168.0.1 → 192.168.0.0/24)\n"
                    "lan = '192.168.0.0/24'\n"
                    "try:\n"
                    "    r = subprocess.run(['ip', 'route', 'show', 'default'], capture_output=True, text=True)\n"
                    "    m = re.search(r'via (\\d+)\\.(\\d+)\\.(\\d+)\\.\\d+', r.stdout)\n"
                    "    if m: lan = f'{m.group(1)}.{m.group(2)}.{m.group(3)}.0/24'\n"
                    "except Exception as e: print('lan detect err:', e)\n"
                    "print('LAN subnet:', lan)\n"
                    "cmds = [\n"
                    "    # 締め出し防止: SSH と WireGuard を先に許可\n"
                    "    ['ufw', 'allow', '22/tcp'],\n"
                    "    ['ufw', 'allow', '51820/udp'],\n"
                    "    ['ufw', 'default', 'deny', 'incoming'],\n"
                    "    ['ufw', 'default', 'allow', 'outgoing'],\n"
                    "]\n"
                    "for sub in (lan, '10.0.0.0/24'):\n"
                    "    for port, proto in (('8000','tcp'),('50000','tcp'),('8443','tcp'),('8889','udp'),('5001','udp')):\n"
                    "        cmds.append(['ufw', 'allow', 'from', sub, 'to', 'any', 'port', port, 'proto', proto])\n"
                    "cmds += [['ufw', '--force', 'enable'], ['ufw', 'reload']]\n"
                    "for c in cmds:\n"
                    "    r = subprocess.run(c, capture_output=True, text=True)\n"
                    "    print(' '.join(c), '→', r.returncode)\n"
                )
                with _tmp.NamedTemporaryFile("w", suffix=".py", delete=False) as _tf:
                    _tf.write(_ufw_py)
                    _ufw_py_path = _tf.name
                async for msg in _run(f"{_sudo} python3 {_ufw_py_path}"): yield msg
                yield _evt("log", msg=T("ufw 設定完了", "ufw configured"))

            yield _evt("log", msg=T("=== DuckDNS IP を今すぐ更新 ===", "=== Updating DuckDNS IP now ==="))
            result = await _run_capture(
                f"curl -s 'https://www.duckdns.org/update?domains={_shlex.quote(ddns_domain)}&token={_shlex.quote(ddns_token)}&ip='")
            if result == "OK":
                yield _evt("log", msg=T("DuckDNS IP 更新完了（5分ごとに自動更新）", "DuckDNS IP updated (auto-updates every 5 min)"))
            else:
                yield _evt("log", msg=T(f"⚠ DuckDNS 更新失敗: {result} — ドメイン/トークンを確認", f"⚠ DuckDNS update failed: {result} — check the domain/token"))

            yield _evt("log", msg=T("=== Android 設定ファイルを生成 ===", "=== Generating the client config file ==="))
            # v5.00: PersistentKeepalive は入れない。常に端末側から通信するので不要で、入れると、VPN アプリに残った
            #   前回の接続(または同じ設定を使う別の端末)が25秒ごとの通信と約2分ごとの鍵更新を続け、使用中の接続を
            #   奪って10〜15秒ずつ音と操作が止まることがある(Pixel 7a の実機ログで確認)。
            client_conf = (
                "[Interface]\n"
                f"PrivateKey = {cli_priv}\n"
                "Address = 10.0.0.2/32\n"
                "DNS = 1.1.1.1\n\n"
                "[Peer]\n"
                f"PublicKey = {srv_pub}\n"
                f"Endpoint = {ddns_domain}.duckdns.org:51820\n"
                "AllowedIPs = 10.0.0.0/24\n"
            )
            yield _evt("log", msg=T("=== セットアップ完了 ===", "=== Setup complete ==="))
            yield _evt("config", text=client_conf, pi_ip=pi_ip)

            if static_ip:
                prefix = ("/" + cidr.split("/")[1]) if "/" in cidr else "/24"
                fixed_cidr = static_ip + prefix
                yield _evt("log", msg=T(f"=== {iface} を固定 IP {fixed_cidr} に設定 ===", f"=== Setting {iface} to static IP {fixed_cidr} ==="))
                # クライアントへIP切替を予告する。これ以降にストリームが切れても「固定IP移行による
                # 想定内の切断」として扱い、新IPへ再接続して完了処理を続行させる
                # (別の固定IPを指定するとセットアップが途中で切れる不具合の対策)。
                yield _evt("ip_switch", new_ip=static_ip, old_ip=pi_ip)
                yield _evt("log", msg=T(f"[診断] iface={iface}  現在IP={pi_ip}  GW={gateway}", f"[diag] iface={iface}  current IP={pi_ip}  GW={gateway}"))
                # nmcli 一覧を Python でパース（シェル grep/cut の引用符問題を回避）
                _nmcli_raw = await _run_capture(
                    "nmcli -t -f NAME,DEVICE connection show --active 2>&1")
                yield _evt("log", msg=T("nmcli一覧: ", "nmcli list: ") + f"{_nmcli_raw[:300] or T('(なし)', '(none)')}")
                con_name = ""
                for _ln in _nmcli_raw.splitlines():
                    if _ln.endswith(f":{iface}"):
                        con_name = _ln[:-(len(iface) + 1)]
                        break
                yield _evt("log", msg=T("接続名=", "connection name=") + f"'{con_name}'")
                if con_name:
                    # 1. まず sudo なしで nmcli を試みる（polkit 経由で許可される場合）
                    yield _evt("log", msg=T("nmcli polkit を試みます（失敗しても sudo で再試行）", "Trying nmcli via polkit (falls back to sudo on failure)"))
                    for _cmd in [
                        f"nmcli connection modify {_shlex.quote(con_name)} ipv4.addresses '{fixed_cidr}'",
                        f"nmcli connection modify {_shlex.quote(con_name)} ipv4.gateway '{gateway}'",
                        f"nmcli connection modify {_shlex.quote(con_name)} ipv4.dns '1.1.1.1'",
                        f"nmcli connection modify {_shlex.quote(con_name)} ipv4.method manual",
                    ]:
                        _o = await _run_capture(f"{_cmd} 2>&1")
                        if _o and "error" not in _o.lower():
                            yield _evt("log", msg=f"  > {_o[:120]}")
                    _chk = await _run_capture(
                        f"nmcli -f ipv4.addresses,ipv4.method connection show {_shlex.quote(con_name)} 2>/dev/null")
                    yield _evt("log", msg=T("NM設定確認: ", "NM settings: ") + f"{_chk}")
                    if "manual" in _chk:
                        async for msg in _run(
                            f"nohup bash -c 'sleep 5 && nmcli connection up {_shlex.quote(con_name)}'"
                            f" > /tmp/nmcli_up.log 2>&1 &"
                        ): yield msg
                        yield _evt("log", msg=T(f"固定IP設定完了 — 約5秒後に {fixed_cidr} で再接続します", f"Static IP set — reconnecting to {fixed_cidr} in about 5 s"))
                    else:
                        # 2. polkit 失敗 → sudo python3 (root) で nmcli modify + ip addr で即時変更
                        yield _evt("log", msg=T("nmcli polkit 失敗 — sudo python3 (root) で IP を直接変更します", "nmcli via polkit failed — changing the IP directly with sudo python3 (root)"))
                        import tempfile as _tempfile2
                        _nm_script = (
                            "import subprocess\n"
                            # NM プロファイルを永続化（live IP は変えない — 安全）
                            f"r = subprocess.run(\n"
                            f"    ['nmcli', 'connection', 'modify', '{con_name}',\n"
                            f"     'ipv4.method', 'manual',\n"
                            f"     'ipv4.addresses', '{fixed_cidr}',\n"
                            f"     'ipv4.gateway', '{gateway}',\n"
                            f"     'ipv4.dns', '1.1.1.1'],\n"
                            "    capture_output=True, text=True)\n"
                            "print('nmcli modify rc:', r.returncode, r.stderr.strip())\n"
                            # 実際のIP切替は“この後デタッチして遅延実行”する。以前は ip addr add /
                            # ip route replace をストリーム中に実行していたため、その付近で接続が切れ
                            # 「valid_lft/旧IP削除8秒後」で止まって見えた(その不具合を修正)。SSEが閉じて
                            # から切り替える: 約4秒後に新IP追加→ルート更新→さらに6秒後に旧IP削除。
                            f"_sw = ('sleep 4; "
                            f"ip addr add {fixed_cidr} dev {iface} 2>/dev/null; "
                            f"ip route replace default via {gateway} dev {iface} 2>/dev/null; "
                            f"sleep 6; ip addr del {cidr} dev {iface} 2>/dev/null')\n"
                            "subprocess.Popen(['bash', '-c', _sw], start_new_session=True)\n"
                            f"print('Static IP switch scheduled: moving to {fixed_cidr} in about 4 s')\n"
                        )
                        with _tempfile2.NamedTemporaryFile(mode='w', suffix='.py', delete=False) as _f2:
                            _f2.write(_nm_script)
                            _nm_path = _f2.name
                        async for msg in _run(f"{_sudo} python3 {_nm_path}"): yield msg
                        yield _evt("log", msg=T(f"固定IP設定完了 — ストリーム終了後に {fixed_cidr} へ移行します（アプリは新IPで続行）", f"Static IP set — switching to {fixed_cidr} after this stream ends (the app continues on the new IP)"))
                else:
                    # dhcpcd フォールバック (Raspberry Pi OS Bullseye 以前)
                    yield _evt("log", msg=T("nmcli 接続未検出 — dhcpcd.conf を使用", "No nmcli connection found — using dhcpcd.conf"))
                    script = (
                        f"import re, pathlib, subprocess\n"
                        f"p = pathlib.Path('/etc/dhcpcd.conf')\n"
                        f"txt = p.read_text() if p.exists() else ''\n"
                        f"txt = re.sub(r'\\ninterface {iface}(\\n[ \\t]+\\S.*)*', '', txt)\n"
                        f"txt = txt.rstrip() + '\\ninterface {iface}\\nstatic ip_address={fixed_cidr}"
                        f"\\nstatic routers={gateway}\\nstatic domain_name_servers=1.1.1.1\\n'\n"
                        f"p.write_text(txt)\n"
                        # dhcpcd 再起動は SSE ストリーム完了後(約5秒後)にバックグラウンドで実行する。
                        # 即時に restart すると接続が切れてセットアップが途中で中断してしまうため。
                        f"subprocess.Popen(['bash', '-c', 'sleep 5 && (systemctl restart dhcpcd 2>/dev/null || service dhcpcd restart 2>/dev/null || true)'],\n"
                        f"    start_new_session=True)\n"
                    )
                    import tempfile as _tempfile
                    with _tempfile.NamedTemporaryFile(mode='w', suffix='.py', delete=False) as _f:
                        _f.write(script)
                        _script_path = _f.name
                    async for msg in _run(f"{_sudo} python3 {_script_path}"): yield msg
                    yield _evt("log", msg=T("固定IP設定完了 (dhcpcd) — 約5秒後に新しい IP で再接続します", "Static IP set (dhcpcd) — reconnecting on the new IP in about 5 s"))

        except Exception as e:
            yield _evt("error", msg=str(e))

    return StreamingResponse(
        _stream(),
        media_type="text/event-stream",
        headers={"Cache-Control": "no-cache", "X-Accel-Buffering": "no"},
    )
APIEOF
# api.py の所有者を実ユーザーに戻す（root で実行した場合の Permission Denied を防ぐ）
chown "$ME:$ME" "$ME_HOME/fastapi/api.py" 2>/dev/null || true
chmod 644 "$ME_HOME/fastapi/api.py" 2>/dev/null || true

# ★ ダウングレード防止: Update Pi / SSHセットアップ経由では直前に最新 api.py が配置され、
#   本スクリプト冒頭(cp ... api.py.bak2)で退避済み。上の埋め込み版はこの create_api.sh を
#   作成した時点のスナップショットで、リリースによっては古い場合がある。
#   bak2(=直前に配置された最新版)があればそれを正として復元し、埋め込み旧版での上書き
#   （＝バージョン不一致・RTTY修正の欠落など）を防ぐ。
if [ -f "$ME_HOME/fastapi/api.py.bak2" ]; then
    cp "$ME_HOME/fastapi/api.py.bak2" "$ME_HOME/fastapi/api.py"
    chown "$ME:$ME" "$ME_HOME/fastapi/api.py" 2>/dev/null || true
    chmod 644 "$ME_HOME/fastapi/api.py" 2>/dev/null || true
    _m "api.py.bak2（配置済み最新版）を復元しました（埋め込み版は未使用）" "Restored api.py.bak2 (the latest placed version; the embedded copy is not used)"
fi

# ─── apt-get sudo 権限チェック ───
# sudo -n true は sudoers に true が無いと失敗するため、apt-get を直接確認する
_HAS_APT=false
if $_HAS_SUDO; then
    _HAS_APT=true
elif sudo -n /usr/bin/apt-get --version > /dev/null 2>&1; then
    _HAS_APT=true
    _m "=== apt-get NOPASSWD 確認 — パッケージインストールを実施 ===" "=== apt-get NOPASSWD confirmed — installing packages ==="
fi

# jt9/wsjtx は v3.01 で mfsk-decode に置き換えたため不要

# ─── numpy インストール: ウォーターフォール FFT 用 ───
_m "=== numpy の確認/インストール ===" "=== Checking/installing numpy ==="
if python3 -c "import numpy" 2>/dev/null; then
    _m "numpy 既存: スキップ" "numpy already installed: skipped"
elif $_HAS_APT; then
    sudo apt-get -o DPkg::Lock::Timeout=180 install -y python3-numpy \
        && _m "numpy インストール完了" "numpy installed" \
        || _m "警告: numpy インストール失敗 — 手動で sudo apt-get install python3-numpy を実行してください" "Warning: numpy install failed — run sudo apt-get install python3-numpy manually"
else
    _m "警告: apt-get 権限なし — SSH で: sudo apt-get install python3-numpy" "Warning: no apt-get permission — via SSH: sudo apt-get install python3-numpy"
fi

# ─── (v3.00 以降: webft8 サーバーは不要。jt9 サーバーサイドデコードに移行) ───
# 旧 server.py はダミーとして残さない。以下の行は削除済み。
if false; then
cat << 'SRVEOF' > /dev/null
#!/usr/bin/env python3
import http.server
import os
import ssl
import urllib.request

def _load_api_key():
    try:
        env_path = os.path.join(os.path.expanduser("~"), "fastapi", ".env")
        with open(env_path) as f:
            for line in f:
                line = line.strip()
                if line.startswith('API_KEY=') and not line.startswith('#'):
                    return line.split('=', 1)[1].strip()
    except Exception:
        pass
    return ''

_API_KEY = _load_api_key()

_VERSION = "2.60"

class WebFt8Handler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header('Cross-Origin-Opener-Policy', 'same-origin')
        self.send_header('Cross-Origin-Embedder-Policy', 'credentialless')
        super().end_headers()

    def guess_type(self, path):
        if str(path).endswith('.wasm'):
            return 'application/wasm'
        return super().guess_type(path)

    def do_GET(self):
        if self.path == '/server_version':
            body = f'{{"version":"{_VERSION}"}}'.encode()
            self.send_response(200)
            self.send_header('Content-Type', 'application/json')
            self.send_header('Content-Length', str(len(body)))
            self.end_headers()
            self.wfile.write(body)
        elif self.path.startswith('/audio_sub'):
            qs = self.path[len('/audio_sub'):]
            url = 'http://127.0.0.1:8000/radio/audio_sub?rate=12000'
            if qs.startswith('?'):
                url += '&' + qs[1:]
            req = None
            try:
                req_obj = urllib.request.Request(url)
                if _API_KEY:
                    req_obj.add_header('X-API-Key', _API_KEY)
                req = urllib.request.urlopen(req_obj, timeout=None)
                self.send_response(200)
                self.send_header('Content-Type', 'application/octet-stream')
                self.send_header('Cross-Origin-Opener-Policy', 'same-origin')
                self.send_header('Cross-Origin-Embedder-Policy', 'credentialless')
                self.send_header('Access-Control-Allow-Origin', '*')
                self.end_headers()
                while True:
                    chunk = req.read(4096)
                    if not chunk:
                        break
                    self.wfile.write(chunk)
                    self.wfile.flush()
            except Exception as e:
                try:
                    self.send_error(503, str(e))
                except Exception:
                    pass
            finally:
                if req:
                    try:
                        req.close()
                    except Exception:
                        pass
        elif self.path in ('/', '/index.html') or self.path.startswith('/index.html?'):
            # Inject SW.ready timeout patch so WASM loading never hangs if the SW
            # has not yet activated (first install / waiting state after unregister).
            try:
                with open('./index.html', 'rb') as f:
                    html = f.read()
                patch = (
                    b'<script>(function(){try{'
                    b'var s=navigator.serviceWorker;if(!s)return;'
                    b'var d=Object.getOwnPropertyDescriptor(Object.getPrototypeOf(s),"ready")'
                    b'||Object.getOwnPropertyDescriptor(s,"ready");'
                    b'if(!d||!d.get)return;var og=d.get;'
                    b'Object.defineProperty(s,"ready",{configurable:true,get:function(){'
                    b'return Promise.race([og.call(s),'
                    b'new Promise(function(r){setTimeout(function(){r(null);},5000);})'
                    b']);}});'
                    b'}catch(e){}})();</script>'
                )
                idx = html.find(b'<head>')
                if idx >= 0:
                    html = html[:idx+6] + patch + html[idx+6:]
                else:
                    html = patch + html
                self.send_response(200)
                self.send_header('Content-Type', 'text/html; charset=utf-8')
                self.send_header('Content-Length', str(len(html)))
                self.end_headers()
                self.wfile.write(html)
            except Exception:
                super().do_GET()
        elif self.path == '/sw.js' or self.path.startswith('/sw.js?'):
            # Append skipWaiting + clients.claim so the SW activates immediately
            # on install. Without this, first-install SW stays in "waiting" state
            # and navigator.serviceWorker.ready never resolves → WASM hangs.
            try:
                with open('./sw.js', 'rb') as f:
                    js = f.read()
                extra = (
                    b"\nself.addEventListener('install',()=>self.skipWaiting());"
                    b"\nself.addEventListener('activate',e=>e.waitUntil(self.clients.claim()));\n"
                )
                js = js + extra
                self.send_response(200)
                self.send_header('Content-Type', 'application/javascript')
                self.send_header('Content-Length', str(len(js)))
                self.end_headers()
                self.wfile.write(js)
            except Exception:
                super().do_GET()
        else:
            super().do_GET()

    def do_POST(self):
        if self.path.startswith('/audio_tx'):
            qs = self.path[len('/audio_tx'):]
            target = 'http://127.0.0.1:8000/radio/audio_tx?rate=12000&ptt=1'
            if qs.startswith('?'):
                target += '&' + qs[1:]
            length = int(self.headers.get('Content-Length', 0))
            body = self.rfile.read(length) if length else b''
            try:
                req_obj = urllib.request.Request(target, data=body, method='POST')
                req_obj.add_header('Content-Type', 'application/octet-stream')
                if _API_KEY:
                    req_obj.add_header('X-API-Key', _API_KEY)
                resp = urllib.request.urlopen(req_obj, timeout=60)
                resp_body = resp.read()
                self.send_response(200)
                self.send_header('Content-Type', 'application/json')
                self.send_header('Content-Length', str(len(resp_body)))
                self.send_header('Access-Control-Allow-Origin', '*')
                self.end_headers()
                self.wfile.write(resp_body)
            except Exception as e:
                try:
                    self.send_error(503, str(e))
                except Exception:
                    pass
        else:
            self.send_response(405)
            self.send_header('Allow', 'GET, POST')
            self.end_headers()

    def log_message(self, format, *args):
        pass

# Refresh all JS files from GitHub on every startup to fix version mismatches after Pi updates.
# Large/binary files (WASM, images, JSON) are only downloaded if missing.
_HERE = os.path.dirname(os.path.abspath(__file__))
_BASE_URL = 'https://raw.githubusercontent.com/jl1nie/webft8/main/docs'
for _f in [
    'index.html', 'app.js', 'sw.js', 'ft8_web.js', 'decode-worker.js',
    'waterfall.js', 'audio-capture.js', 'audio-output.js', 'audio-processor.js',
    'ft8-period.js', 'qso.js', 'cat.js', 'gps-nmea.js',
    'qso-log.js', 'wav-save.js', 'ble-transport.js', 'rig-profiles.json',
]:
    try:
        with urllib.request.urlopen(_BASE_URL + '/' + _f, timeout=30) as _r:
            with open(os.path.join(_HERE, _f), 'wb') as _out:
                _out.write(_r.read())
    except Exception:
        pass
for _f in ['ft8_web_bg.wasm', 'manifest.json', 'icon-192.png', 'icon-512.png']:
    if not os.path.exists(os.path.join(_HERE, _f)):
        try:
            with urllib.request.urlopen(_BASE_URL + '/' + _f, timeout=60) as _r:
                with open(os.path.join(_HERE, _f), 'wb') as _out:
                    _out.write(_r.read())
        except Exception:
            pass

httpd = http.server.ThreadingHTTPServer(('0.0.0.0', 8443), WebFt8Handler)
ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
ctx.load_cert_chain('./server.pem')
httpd.socket = ctx.wrap_socket(httpd.socket, server_side=True)
httpd.serve_forever()
SRVEOF
fi
# ─── (ここまで削除済み旧 webft8 ブロック) ───

# 旧 webft8 systemd サービスが残っていれば停止・無効化
if $_HAS_SUDO && systemctl is-active webft8 > /dev/null 2>&1; then
    sudo systemctl stop webft8 2>/dev/null || true
    sudo systemctl disable webft8 2>/dev/null || true
    _m "旧 webft8.service を停止・無効化" "Stopped and disabled the old webft8.service"
fi

# ── 誤送信(誤発信)防止: ModemManager を無効化 ───
# 新しい USB シリアル(= CAT ケーブル)検出時に ModemManager が RTS/DTR 制御線をトグルして
# 誤発信を起こすのを防ぐ。Update Pi(更新パス)経由でも確実に適用する(無線専用 Pi のため副作用なし)。
if $_HAS_SUDO; then
    sudo systemctl stop ModemManager 2>/dev/null || true
    sudo systemctl mask ModemManager 2>/dev/null || true
    _m "ModemManager を無効化(mask)しました（USB-CAT 接続時の誤発信防止）" "ModemManager disabled (masked) to prevent accidental TX on USB-CAT"
fi

# ─── cw_bridge.py: 独立 UDP→Serial CW ブリッジ (タイムスタンプ変換方式) ───
cat << 'CWBEOF' > $ME_HOME/cw_bridge.py
#!/usr/bin/env python3
"""M5ATOM RemoteKeyer CW ブリッジ  v2.04

シリアルモード (M5ATOMLite / 旧バージョン互換):
    python3 cw_bridge.py /dev/ttyUSBx
    python3 cw_bridge.py --mode serial /dev/ttyUSBx

USB-NCMモード (M5ATOMS3Lite):
    python3 cw_bridge.py --mode ncm [SERVER_NCM_IP]
    python3 cw_bridge.py --mode ncm               # デフォルト: 192.168.7.1

USB-NCM モードについて:
    ATOM S3 Lite サーバーが USB-NCM デバイスとして Pi に接続されます。
    Pi が USB ホストとなり、DHCP で 192.168.7.2 を取得します。
    cw_bridge は UDP でサーバー (192.168.7.1:8888) と直接通信します。
    シリアル通信は不要です。
"""
import argparse
import json
import os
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
# エントリーポイント
# ─────────────────────────────────────────────────────────────────────────────
def main():
    parser = argparse.ArgumentParser(description="RemoteKeyer CW ブリッジ")
    parser.add_argument("--mode", choices=["serial", "ncm"], default=None,
                        help="動作モード: serial (デフォルト) / ncm")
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

    if args.mode == "ncm":
        server_ip = args.arg if args.arg and not args.arg.startswith("/dev/") else "192.168.7.1"
        run_ncm(server_ip)
    else:
        dev = args.arg or "/dev/ttyUSB0"
        run_serial(dev)

if __name__ == "__main__":
    main()
CWBEOF
chmod +x $ME_HOME/cw_bridge.py
_m "cw_bridge.py 生成完了" "cw_bridge.py created"

# ── Direwolf ADEVICE を自動修正 ───────────────────────────────
# Pi 更新・Direwolf 再インストール後もデバイスを正しく保つ
if [ -f "$ME_HOME/direwolf.conf" ]; then
    _dw_dev=$(grep "^ALSA_CAPTURE=" $ME_HOME/fastapi/.env 2>/dev/null | cut -d= -f2)
    [ -z "$_dw_dev" ] && _dw_dev="plughw:CARD=CODEC,DEV=0"
    if grep -q "^ADEVICE" "$ME_HOME/direwolf.conf"; then
        sed -i "s|^ADEVICE .*|ADEVICE null $_dw_dev|" "$ME_HOME/direwolf.conf"
    else
        sed -i "1s|^|ADEVICE null $_dw_dev\n|" "$ME_HOME/direwolf.conf"
    fi
    _m "direwolf.conf ADEVICE を自動更新: null $_dw_dev" "direwolf.conf ADEVICE updated: null $_dw_dev"
    if $_HAS_SUDO; then
        sudo systemctl restart direwolf && _m "direwolf 再起動完了" "direwolf restarted" || true
    fi
fi

# ─── Hamlib 4.7.2 バックグラウンドビルド ───
HAMLIB_VER="4.7.2"
_HAMLIB_PREFIX="$HOME/.local"
if "$_HAMLIB_PREFIX/bin/rigctld" --version 2>/dev/null | grep -qF "$HAMLIB_VER" || \
   rigctld --version 2>/dev/null | grep -qF "$HAMLIB_VER"; then
    _m "Hamlib $HAMLIB_VER 既存: スキップ" "Hamlib $HAMLIB_VER already installed: skipped"
else
    _m "Hamlib $HAMLIB_VER バックグラウンドビルド開始 (ログ: /tmp/hamlib_build.log)" "Hamlib $HAMLIB_VER background build started (log: /tmp/hamlib_build.log)"
    (
        set -e
        _PREFIX="$HOME/.local"
        _m "=== Hamlib ${HAMLIB_VER} ビルド開始 $(date) ===" "=== Hamlib ${HAMLIB_VER} build started $(date) ==="
        _m "インストール先: ${_PREFIX}" "Install prefix: ${_PREFIX}"
        sudo -n apt-get -o DPkg::Lock::Timeout=120 install -y \
            build-essential libtool autoconf automake libusb-dev pkg-config \
            && _m "依存パッケージ OK" "Dependencies OK" || _m "警告: 依存パッケージ失敗" "Warning: dependencies failed"
        cd /tmp
        rm -rf hamlib-${HAMLIB_VER} hamlib-${HAMLIB_VER}.tar.gz
        wget --progress=dot:mega "https://github.com/Hamlib/Hamlib/releases/download/${HAMLIB_VER}/hamlib-${HAMLIB_VER}.tar.gz"
        tar xf hamlib-${HAMLIB_VER}.tar.gz
        cd hamlib-${HAMLIB_VER}
        mkdir -p "${_PREFIX}/bin" "${_PREFIX}/lib"
        ./configure --disable-static --prefix="${_PREFIX}" \
            LDFLAGS="-Wl,-rpath,${_PREFIX}/lib"
        make -j$(nproc)
        make install
        echo "Hamlib $("${_PREFIX}/bin/rigctld" --version 2>/dev/null | head -1) インストール完了 $(date)"
        echo "=== DONE ==="
    ) >> /tmp/hamlib_build.log 2>&1 &
    _m "バックグラウンドビルド PID=$! 開始" "Background build started PID=$!"
fi

# mfsk-decode バイナリが未存在の場合のみバックグラウンドでビルド
if [ ! -f "$HOME/mfsk-decode/target/release/mfsk-decode" ]; then
_m "mfsk-decode が未ビルド → バックグラウンドビルド開始" "mfsk-decode not built → background build started"
(
    set -e
    _m "=== mfsk-decode ビルド開始 $(date) ===" "=== mfsk-decode build started $(date) ===" > /tmp/mfsk_build.log 2>&1

    # Rust インストール (未インストールの場合)
    if ! command -v cargo >/dev/null 2>&1 && [ ! -f "$HOME/.cargo/env" ]; then
        _m "Rust をインストール中..." "Installing Rust..." >> /tmp/mfsk_build.log 2>&1
        curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \
            | sh -s -- -y --no-modify-path >> /tmp/mfsk_build.log 2>&1
    fi
    . "$HOME/.cargo/env"

    # ソースを展開
    mkdir -p "$HOME/mfsk-decode/src"

    cat << 'CARGO_EOF' > "$HOME/mfsk-decode/Cargo.toml"
[package]
name        = "mfsk-decode"
version     = "0.18.0"
edition     = "2021"
publish     = false

[[bin]]
name = "mfsk-decode"
path = "src/main.rs"

[dependencies]
mfsk-core = { git = "https://github.com/jl1nie/mfsk-core", tag = "v0.18.0", package = "mfsk-core", features = ["fft-rustfft", "ft8", "ft4"] }
hound = "3"

[profile.release]
opt-level = 3
lto = true
codegen-units = 1
CARGO_EOF

    cat << 'MAIN_EOF' > "$HOME/mfsk-decode/src/main.rs"
use std::collections::HashSet;
use std::env;
use std::io::{self, Write};
use mfsk_core::ft8::Ft8;
use mfsk_core::ft4::Ft4;
use mfsk_core::decoder::{DecodeParams, Decoder, Depth, SlotInput};
fn main() {
    let args: Vec<String> = env::args().collect();
    let mut wav_path: Option<String> = None;
    let mut freq_min: f32 = 100.0;
    let mut freq_max: f32 = 3000.0;
    let mut is_ft4 = false;
    let mut depth: u8 = 1;
    let mut i = 1;
    while i < args.len() {
        match args[i].as_str() {
            "-c"|"--my-call" => { i+=2; }
            "-x"|"--dx-call" => { i+=2; }
            "--freq-min" => { freq_min = args.get(i+1).and_then(|s|s.parse().ok()).unwrap_or(100.0); i+=2; }
            "--freq-max" => { freq_max = args.get(i+1).and_then(|s|s.parse().ok()).unwrap_or(3000.0); i+=2; }
            "--depth"|"--sic-rounds" => { depth = args.get(i+1).and_then(|s|s.parse().ok()).unwrap_or(1); i+=2; }
            "-k"|"--known-call" => { i+=2; }
            "--ft4" => { is_ft4 = true; i+=1; }
            arg if !arg.starts_with('-') => { wav_path = Some(arg.to_string()); i+=1; }
            _ => { i+=1; }
        }
    }
    let wav_path = match wav_path {
        Some(p) => p,
        None => { eprintln!("Usage: mfsk-decode [--ft4] [--freq-min HZ] [--freq-max HZ] [--depth 1|2|3] <wav>"); std::process::exit(1); }
    };
    let audio = match load_wav_12khz(&wav_path) {
        Ok(a) => a,
        Err(e) => { eprintln!("[mfsk-decode] WAV load error: {}", e); std::process::exit(1); }
    };
    let d = match depth { 1 => Depth::Fast, 3 => Depth::Deep, _ => Depth::Normal };
    let slot = SlotInput::i16(&audio);
    let stdout = io::stdout();
    let mut seen: HashSet<String> = HashSet::new();
    if is_ft4 {
        let mut dec = Decoder::<Ft4>::new(DecodeParams::for_band((freq_min, freq_max)).depth(d));
        let result = dec.decode(&slot);
        for row in &result.rows {
            let decoded = &row.decoded;
            let text = decoded.text.clone();
            if !seen.insert(text.clone()) { continue; }
            let escaped = text.replace('\\', "\\\\").replace('"', "\\\"").replace('\n', "\\n").replace('\r', "\\r");
            let line = format!("{{\"freq\":{:.1},\"snr\":{:.1},\"dt\":{:.2},\"msg\":\"{}\"}}",
                decoded.freq_hz, decoded.snr_db, decoded.dt_sec, escaped);
            let mut out = stdout.lock(); writeln!(out, "{}", line).ok(); let _ = out.flush();
        }
    } else {
        let mut dec = Decoder::<Ft8>::new(DecodeParams::for_band((freq_min, freq_max)).depth(d));
        let result = dec.decode(&slot);
        for row in &result.rows {
            let decoded = &row.decoded;
            let text = decoded.text.clone();
            if !seen.insert(text.clone()) { continue; }
            let escaped = text.replace('\\', "\\\\").replace('"', "\\\"").replace('\n', "\\n").replace('\r', "\\r");
            let line = format!("{{\"freq\":{:.1},\"snr\":{:.1},\"dt\":{:.2},\"msg\":\"{}\"}}",
                decoded.freq_hz, decoded.snr_db, decoded.dt_sec, escaped);
            let mut out = stdout.lock(); writeln!(out, "{}", line).ok(); let _ = out.flush();
        }
    }
}
fn load_wav_12khz(path: &str) -> Result<Vec<i16>, Box<dyn std::error::Error>> {
    let mut reader = hound::WavReader::open(path)?;
    let spec = reader.spec();
    if spec.channels != 1 { return Err(format!("mono expected, got {} ch", spec.channels).into()); }
    if spec.sample_rate != 12000 { eprintln!("[mfsk-decode] warning: {} Hz", spec.sample_rate); }
    let samples: Vec<i16> = match (spec.sample_format, spec.bits_per_sample) {
        (hound::SampleFormat::Int, 16) => reader.samples::<i16>().map(|s| s.unwrap_or(0)).collect(),
        (hound::SampleFormat::Float, _) => reader.samples::<f32>().map(|s| (s.unwrap_or(0.0).clamp(-1.0, 1.0) * 32767.0) as i16).collect(),
        (hound::SampleFormat::Int, b) => { let scale = (1i64 << (b-1)) as f64; reader.samples::<i32>().map(|s| ((s.unwrap_or(0) as f64 / scale) * 32767.0) as i16).collect() }
    };
    Ok(samples)
}
MAIN_EOF

    cd "$HOME/mfsk-decode"
    # Rust 1.93+ が必要 (mfsk-core の rust-version に合わせる)
    rustup install stable --no-self-update >> /tmp/mfsk_build.log 2>&1 || true
    rustup override set stable >> /tmp/mfsk_build.log 2>&1 || true
    cargo build --release >> /tmp/mfsk_build.log 2>&1 && echo "v0.18.0" > "$HOME/mfsk-decode/BUILT_TAG"   # v4.24: built tag for /admin/version
    _m "mfsk-decode ビルド完了: $(ls -lh target/release/mfsk-decode)" "mfsk-decode build complete: $(ls -lh target/release/mfsk-decode)" >> /tmp/mfsk_build.log 2>&1
    echo "=== DONE ===" >> /tmp/mfsk_build.log 2>&1
) >> /tmp/mfsk_build.log 2>&1 &
_MFSK_PID=$!
disown $_MFSK_PID 2>/dev/null || true
_m "mfsk-decode バックグラウンドビルド PID=$_MFSK_PID 開始 (ログ: /tmp/mfsk_build.log)" "mfsk-decode background build started PID=$_MFSK_PID (log: /tmp/mfsk_build.log)"
fi

# ─── ft8_encode ビルド (FT8/FT4 PCM エンコーダー) ───
# sudo不要: $ME_HOME以下にクローン・ビルド・インストール
# api.pyは /usr/local/bin/ft8_encode と $ME_HOME/fastapi/ft8_encode の両方を確認する
_FT8_LOCAL="$ME_HOME/fastapi/ft8_encode"
if true; then  # 常に最新ソースで再ビルド
    _m "=== ft8_encode をビルド中 (sudo不要) ===" "=== Building ft8_encode (no sudo needed) ==="
    # g++ / git が無ければインストール試行。git は clone に必須。
    # 以前は「g++ が無いときだけ」install していたため、g++ はあるが git が無い環境で
    # git clone が "git: command not found" で失敗していた(その不具合を修正)。
    if ! command -v g++ > /dev/null 2>&1 || ! command -v git > /dev/null 2>&1; then
        if $_HAS_APT; then
            sudo apt-get install -y g++ git 2>/dev/null || true
        else
            _m "警告: g++/git が見つかりません。先に sudo apt-get install -y g++ git を実行してください" "Warning: g++/git not found. Run sudo apt-get install -y g++ git first"
        fi
    fi
    _FT8LIB="$ME_HOME/ft8_lib"
    # 不完全な残骸(ft8/encode.c が無い＝前回クローン途中失敗)は作り直す
    if [ -d "$_FT8LIB" ] && [ ! -e "$_FT8LIB/ft8/encode.c" ]; then
        _m "不完全な ft8_lib を削除して再取得します" "Removing the incomplete ft8_lib and fetching it again"
        rm -rf "$_FT8LIB"
    fi
    if [ ! -d "$_FT8LIB" ]; then
        if command -v git > /dev/null 2>&1; then
            git clone --depth=1 https://github.com/kgoba/ft8_lib "$_FT8LIB" \
                && _m "ft8_lib クローン完了: $_FT8LIB" "ft8_lib cloned: $_FT8LIB" \
                || { _m "警告: ft8_lib クローン失敗 — FT8 TX 不可" "Warning: ft8_lib clone failed — FT8 TX unavailable"; rm -rf "$_FT8LIB"; }
        else
            _m "警告: git が無いため ft8_lib を取得できません — FT8 TX 不可" "Warning: git is missing, cannot fetch ft8_lib — FT8 TX unavailable"
        fi
    fi
    if [ -d "$_FT8LIB" ] && command -v g++ > /dev/null 2>&1; then
        cat > "$_FT8LIB/ft8_encode_main.cpp" << 'FT8CPPEOF'
// ft8_encode_main.cpp — FT8 PCM encoder (FT8 only, no FT4 dependency)
// Usage: ft8_encode <message> <base_hz> [sample_rate] [is_ft4_ignored]
// Output: raw S16_LE mono PCM to stdout
#include <cstdio>
#include <cstdlib>
#include <cmath>
#include <cstdint>
#include "ft8/message.h"
#include "ft8/encode.h"
#include "ft8/constants.h"
static bool noop_lookup(ftx_callsign_hash_type_t, uint32_t, char* c) {
    if (c) c[0] = '\0';
    return false;
}
static void noop_save(const char*, uint32_t) {}
static ftx_callsign_hash_interface_t s_hash = { noop_lookup, noop_save };
int main(int argc, char* argv[]) {
    if (argc < 3) {
        fprintf(stderr, "Usage: ft8_encode <message> <base_hz> [sample_rate]\n");
        return 1;
    }
    const char* msg_text    = argv[1];
    float       base_hz     = (float)atof(argv[2]);
    int         sample_rate = (argc > 3) ? atoi(argv[3]) : 12000;
    ftx_message_t msg = {};
    ftx_message_rc_t rc = ftx_message_encode(&msg, &s_hash, msg_text);
    if (rc != FTX_MESSAGE_RC_OK) {
        fprintf(stderr, "ftx_message_encode failed rc=%d for '%s'\n", rc, msg_text);
        return 2;
    }
    uint8_t tones[FT8_NN] = {};
    ft8_encode(msg.payload, tones);
    int samp_per_sym = (int)(FT8_SYMBOL_PERIOD * sample_rate + 0.5f);
    int n_samples    = FT8_NN * samp_per_sym;
    int16_t* pcm = (int16_t*)malloc(n_samples * sizeof(int16_t));
    if (!pcm) { fprintf(stderr, "malloc failed\n"); return 3; }
    float phase   = 0.0f;
    const float TWO_PI = 6.28318530718f;
    for (int i = 0; i < FT8_NN; i++) {
        float freq   = base_hz + tones[i] / FT8_SYMBOL_PERIOD;
        float dphase = TWO_PI * freq / sample_rate;
        int   base_i = i * samp_per_sym;
        for (int j = 0; j < samp_per_sym; j++) {
            pcm[base_i + j] = (int16_t)(sinf(phase) * 14000.0f);
            phase += dphase;
            if (phase >= TWO_PI) phase -= TWO_PI;
        }
    }
    fwrite(pcm, sizeof(int16_t), n_samples, stdout);
    free(pcm);
    return 0;
}
FT8CPPEOF
        # ft8_lib の .c ファイルを収集（kiss_fft依存のデコーダー系ファイルを除外）
        _FT8_CSRCS=""
        for _f in "$_FT8LIB"/ft8/*.c "$_FT8LIB"/ft4/*.c "$_FT8LIB"/common/*.c; do
            if [ -f "$_f" ] && ! grep -q "kiss_fft" "$_f"; then
                _FT8_CSRCS="$_FT8_CSRCS $_f"
            fi
        done
        g++ -fpermissive -O2 -std=c++17 -I"$_FT8LIB" \
            $_FT8_CSRCS \
            "$_FT8LIB/ft8_encode_main.cpp" \
            -lm -o "$_FT8_LOCAL" \
            && _m "ft8_encode ビルド完了: $_FT8_LOCAL" "ft8_encode built: $_FT8_LOCAL" \
            || _m "警告: ft8_encode ビルド失敗 — FT8 TX 不可" "Warning: ft8_encode build failed — FT8 TX unavailable"
        # sudo が使えれば /usr/local/bin にもコピー
        if [ -f "$_FT8_LOCAL" ] && $_HAS_SUDO; then
            sudo cp "$_FT8_LOCAL" /usr/local/bin/ft8_encode \
                && _m "ft8_encode → /usr/local/bin/ にもインストール" "ft8_encode also installed to /usr/local/bin/"
        fi
    fi
fi

# ─── 現在のIPアドレスを固定IP化（DHCP → 静的・接続は維持） ───
# セットアップ時に Pi の現在IPをそのまま固定にして、再起動後もIPが変わらないようにする。
# 現在IPのまま固定化するので ip addr del 等のライブ切替は行わず、接続を切らない（冪等）。
# これにより「毎回IPが変わって繋がらない」を防ぎ、以後 WireGuard 等が安定したIP上で動く。
_m "=== 現在のIPを固定IP化 ===" "=== Making the current IP static ==="
if $_HAS_SUDO; then
    _SIP_ROUTE=$(ip route 2>/dev/null | grep '^default' | grep 'dev wlan' | head -1)
    [ -z "$_SIP_ROUTE" ] && _SIP_ROUTE=$(ip route 2>/dev/null | grep '^default' | head -1)
    _SIP_IFACE=$(echo "$_SIP_ROUTE" | sed -n 's/.*dev \([^ ]*\).*/\1/p')
    _SIP_GW=$(echo "$_SIP_ROUTE" | sed -n 's/.*via \([0-9.]*\).*/\1/p')
    [ -z "$_SIP_IFACE" ] && _SIP_IFACE=wlan0
    [ -z "$_SIP_GW" ] && _SIP_GW=192.168.1.1
    _SIP_CIDR=$(ip addr show "$_SIP_IFACE" 2>/dev/null | grep 'inet ' | awk '{print $2}' | head -1)
    _SIP_IP=${_SIP_CIDR%/*}
    _SIP_PREFIX=${_SIP_CIDR#*/}
    [ -z "$_SIP_PREFIX" ] && _SIP_PREFIX=24
    if [ -z "$_SIP_IP" ]; then
        _m "警告: 現在IPの取得に失敗 — 固定IP化スキップ" "Warning: could not get the current IP — static IP skipped"
    elif command -v nmcli >/dev/null 2>&1; then
        # アクティブ接続名(DEVICE==iface のもの)を取得。NAMEに':'が含まれても末尾:DEVICEのみ除去。
        _SIP_CON=$(nmcli -t -f NAME,DEVICE connection show --active 2>/dev/null \
            | awk -F: -v ifc="$_SIP_IFACE" '$NF==ifc{sub(/:[^:]*$/,""); print; exit}')
        if [ -n "$_SIP_CON" ]; then
            sudo nmcli connection modify "$_SIP_CON" ipv4.method manual \
                ipv4.addresses "${_SIP_IP}/${_SIP_PREFIX}" ipv4.gateway "$_SIP_GW" ipv4.dns "1.1.1.1" 2>/dev/null \
                && _m "固定IP設定(nmcli): ${_SIP_IP}/${_SIP_PREFIX} gw ${_SIP_GW} [${_SIP_CON}]" "Static IP set (nmcli): ${_SIP_IP}/${_SIP_PREFIX} gw ${_SIP_GW} [${_SIP_CON}]" \
                || _m "警告: nmcli での固定IP設定に失敗" "Warning: setting the static IP with nmcli failed"
        else
            _m "警告: ${_SIP_IFACE} のアクティブ接続が見つからず — 固定IP化スキップ" "Warning: no active connection on ${_SIP_IFACE} — static IP skipped"
        fi
    elif [ -f /etc/dhcpcd.conf ]; then
        sudo python3 - "$_SIP_IFACE" "${_SIP_IP}/${_SIP_PREFIX}" "$_SIP_GW" <<'PYSIP'
import sys, re, pathlib
iface, cidr, gw = sys.argv[1], sys.argv[2], sys.argv[3]
p = pathlib.Path('/etc/dhcpcd.conf')
txt = p.read_text() if p.exists() else ''
txt = re.sub(r'\ninterface %s(\n[ \t]+\S.*)*' % re.escape(iface), '', txt)
txt = txt.rstrip() + '\ninterface %s\nstatic ip_address=%s\nstatic routers=%s\nstatic domain_name_servers=1.1.1.1\n' % (iface, cidr, gw)
p.write_text(txt)
print('固定IP設定(dhcpcd): %s gw %s' % (cidr, gw))
PYSIP
    else
        _m "nmcli も dhcpcd も無し — 固定IP化スキップ" "Neither nmcli nor dhcpcd found — static IP skipped"
    fi
else
    _m "sudo 権限なし — 固定IP化スキップ (Connect画面の「固定IP設定」から後で設定可)" "No sudo permission — static IP skipped (you can set it later from "Set Static IP" on the Connect screen)"
fi

echo "=== DONE ==="
_m "=== fastapi を再起動中 ===" "=== Restarting fastapi ==="
if $_HAS_SUDO; then
    sudo systemctl restart fastapi fastapi-audio && _m "systemd restart 完了" "systemd restart done" \
        || _m "警告: systemd restart 失敗" "Warning: systemd restart failed"
else
    # sudo なし: uvicorn を pkill + nohup で再起動
    pkill -TERM -f 'uvicorn api' 2>/dev/null || true
    sleep 2
    cd $ME_HOME/fastapi
    nohup $ME_HOME/fastapi/bin/uvicorn api:app --host 0.0.0.0 --port 8000 \
        >> /tmp/uvicorn_restart.log 2>&1 &
    _m "uvicorn を nohup で起動 (pid=$!)" "Started uvicorn with nohup (pid=$!)"
fi
