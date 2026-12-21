#!/bin/bash
# v4.21: 表示言語 (アプリが WRC_LANG=en を渡すと英語。未指定は日本語)
case "${WRC_LANG:-ja}" in en*) _WRC_EN=1 ;; *) _WRC_EN=0 ;; esac
_m() { if [ "$_WRC_EN" = 1 ]; then echo "$2"; else echo "$1"; fi; }
_t() { if [ "$_WRC_EN" = 1 ]; then printf '%s' "$2"; else printf '%s' "$1"; fi; }
# Wifi_Rig_CTRL Raspberry Pi 環境セットアップ
# 初回・再実行どちらも安全（べき等）
# 実行方法: sudo bash setup_fastapi_radio.sh
# ※ set -e は使わない — 一部ステップの失敗で全体が止まらないよう

ME=${SUDO_USER:-$(whoami)}
if [ "$ME" = "root" ]; then
    _m "ERROR: sudo 経由で実行してください: sudo bash setup_fastapi_radio.sh" "ERROR: run it via sudo: sudo bash setup_fastapi_radio.sh"
    exit 1
fi
ME_HOME=$(getent passwd "$ME" | cut -d: -f6)

_m "=== Wifi_Rig_CTRL セットアップ開始 (ユーザー: $ME, HOME: $ME_HOME) ===" "=== Wifi_Rig_CTRL setup started (user: $ME, HOME: $ME_HOME) ==="

# ── パッケージインストール ─────────────────────────────────────
sudo apt update -y
sudo apt install -y \
    build-essential libtool libusb-1.0-0-dev libncurses-dev \
    git autoconf automake pkg-config \
    ffmpeg alsa-utils sox \
    minimodem \
    python3-pip python3-venv \
    cmake libasound2-dev \
    openssl wget curl

# ── スワップ増設（Rust/mfsk-decode ビルドの OOM 対策）──────────
# Pi は RAM が少なく、rustfft 等のコンパイルで rustc が OOM(signal 9)で落ちやすい。
# スワップが ~1.4GB 未満なら 2GB に増やす（dphys-swapfile 優先、無ければ /swapfile）。べき等。
_SWAP_KB=$(awk '/SwapTotal/{print $2}' /proc/meminfo 2>/dev/null || echo 0)
if [ "${_SWAP_KB:-0}" -lt 1500000 ]; then
    _m "=== スワップを 2GB に増設中（ビルドのメモリ不足対策）===" "=== Increasing swap to 2 GB (prevents out-of-memory during builds) ==="
    if [ -f /etc/dphys-swapfile ]; then
        sudo dphys-swapfile swapoff 2>/dev/null || true
        sudo sed -i 's/^CONF_SWAPSIZE=.*/CONF_SWAPSIZE=2048/' /etc/dphys-swapfile
        grep -q '^CONF_SWAPSIZE=' /etc/dphys-swapfile || echo 'CONF_SWAPSIZE=2048' | sudo tee -a /etc/dphys-swapfile >/dev/null
        sudo dphys-swapfile setup 2>/dev/null || true
        sudo dphys-swapfile swapon 2>/dev/null || true
    elif [ ! -f /swapfile ]; then
        sudo fallocate -l 2G /swapfile 2>/dev/null || sudo dd if=/dev/zero of=/swapfile bs=1M count=2048 2>/dev/null
        sudo chmod 600 /swapfile && sudo mkswap /swapfile >/dev/null 2>&1 && sudo swapon /swapfile 2>/dev/null || true
        grep -q '^/swapfile' /etc/fstab || echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab >/dev/null
    fi
    _m "スワップ: $(free -h 2>/dev/null | awk '/Swap/{print $2}')" "Swap: $(free -h 2>/dev/null | awk '/Swap/{print $2}')"
else
    _m "スワップは十分です ($(free -h 2>/dev/null | awk '/Swap/{print $2}')) — 増設不要" "Swap is sufficient ($(free -h 2>/dev/null | awk '/Swap/{print $2}')) — no change needed"
fi

# ── USB シリアルドライバー（FTDI / CH340）─────────────────────
sudo modprobe ftdi_sio 2>/dev/null || true
sudo modprobe ch341   2>/dev/null || true
grep -q "ftdi_sio" /etc/modules || echo "ftdi_sio" | sudo tee -a /etc/modules
grep -q "ch341"    /etc/modules || echo "ch341"    | sudo tee -a /etc/modules

# ── 誤送信(誤発信)防止: ModemManager を無効化 ─────────────────
# ModemManager は新しい USB シリアル(= CAT ケーブル)を検出すると自動でポートを開いて
# 探りを入れ、その際に RTS/DTR 制御線をトグルする。PTT を RTS/DTR に割り当てている構成では
# これが意図しない送信(誤発信)の原因になるため無効化する(無線専用 Pi のため副作用なし)。
sudo systemctl stop ModemManager 2>/dev/null || true
sudo systemctl mask ModemManager 2>/dev/null || true
_m "ModemManager を無効化(mask)しました（USB-CAT 接続時の誤発信防止）" "ModemManager disabled (masked) to prevent accidental TX on USB-CAT"

# ── Wi-Fi 省電力(パワーセーブ)を無効化 ───────────────────────
# Pi Zero 2W は Wi-Fi パワーセーブ有効だとアイドル時に無線が眠り「ネットワークから消える/
# Unknown host」が頻発する。恒久化(conf.d)＋即時適用(iw)で無効化する。
# ※ SSH は Wi-Fi 経由のため NetworkManager の restart は行わない(セッション切断防止)。
#    conf.d は次回起動(本スクリプト末尾で再起動推奨)から恒久的に効く。
if command -v nmcli >/dev/null 2>&1; then
    sudo mkdir -p /etc/NetworkManager/conf.d
    printf '[connection]\nwifi.powersave = 2\n' | sudo tee /etc/NetworkManager/conf.d/wifi-powersave-off.conf >/dev/null
    _m "Wi-Fi パワーセーブ恒久無効化 (NetworkManager wifi.powersave=2, 再起動後有効)" "Wi-Fi power save permanently disabled (NetworkManager wifi.powersave=2, effective after reboot)"
fi
# 即時適用(再起動前から効かせる・接続は切らない)。失敗は無視。
for _wif in wlan0 wlan1; do sudo iw dev "$_wif" set power_save off 2>/dev/null && echo "iw $_wif power_save off" || true; done

# ── WiFi 自動復帰ウォッチドッグ ──────────────────────────────
# RF/AP/ドライバ要因で wlan0 が association を失い「ping も SSH も通らない」完全断に
# 陥った時、Pi 自身が自動で復帰する(固定IP運用でも DHCP とは独立に機能)。
# 20秒ごとにゲートウェイへ ping → 失敗で nmcli 再接続、連続失敗で brcmfmac を再ロード。
sudo tee /usr/local/bin/wifi-watchdog.sh >/dev/null <<'WDEOF'
#!/bin/bash
IFACE=wlan0
fails=0
while true; do
    gw="$(ip -4 route show default dev "$IFACE" 2>/dev/null | awk '/default/{print $3; exit}')"
    if [ -n "$gw" ] && ping -c1 -W2 "$gw" >/dev/null 2>&1; then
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
sudo chmod +x /usr/local/bin/wifi-watchdog.sh
sudo tee /etc/systemd/system/wifi-watchdog.service >/dev/null <<'WSEOF'
[Unit]
Description=WiFi auto-recovery watchdog (re-associate wlan0 / reload driver)
After=network.target NetworkManager.service
Wants=network.target

[Service]
Type=simple
ExecStart=/usr/local/bin/wifi-watchdog.sh
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
WSEOF
sudo systemctl daemon-reload
sudo systemctl enable --now wifi-watchdog.service 2>/dev/null || sudo systemctl enable wifi-watchdog.service
_m "WiFi 自動復帰ウォッチドッグを有効化 (wifi-watchdog.service)" "Wi-Fi auto-recovery watchdog enabled (wifi-watchdog.service)"

# ── Hamlib ビルド・インストール（未インストールの場合のみ）────
# 判定は PATH 上の rigctl ではなく /usr/local/bin/rigctl で行う（apt 版 /usr/bin/rigctl が残っていても誤判定しない）
# --version はライブラリ側のバージョンを表示するため、apt 版 libhamlib を誤って読み込んでいる場合も再ビルド対象になる
if ! /usr/local/bin/rigctl --version 2>/dev/null | grep -q "4\.7\.2"; then
    _m "=== Hamlib 4.7.2 をビルド中 ===" "=== Building Hamlib 4.7.2 ==="
    cd "$ME_HOME"
    wget -q https://github.com/Hamlib/Hamlib/releases/download/4.7.2/hamlib-4.7.2.tar.gz
    tar xf hamlib-4.7.2.tar.gz
    cd hamlib-4.7.2
    # rpath を埋め込み、apt 版 libhamlib (同じ soname libhamlib.so.4) より /usr/local/lib を必ず優先させる
    # --disable-static: 静的ライブラリを作らずビルド量を約半分に。--without-cxx-binding: 不要なC++束縛を省略
    #   (rigctld はCのみ使用)。Pi Zero 2W のビルド時間を大幅短縮。
    ./configure --prefix=/usr/local --disable-static --without-cxx-binding LDFLAGS="-Wl,-rpath,/usr/local/lib"
    # 512MB機(Zero 2W)は -j4 だとスワップで逆に遅く/OOMになるため -j2 に抑える（1GB未満判定）
    HJOBS=$(nproc); [ "$(awk '/MemTotal/{print $2}' /proc/meminfo 2>/dev/null || echo 999999)" -lt 1048576 ] && HJOBS=2
    echo "Hamlib make -j${HJOBS}"
    make -j"$HJOBS"
    sudo make install
    echo "/usr/local/lib" | sudo tee /etc/ld.so.conf.d/hamlib.conf
    sudo ldconfig
    cd "$ME_HOME"
    rm -rf hamlib-4.7.2 hamlib-4.7.2.tar.gz
    _m "Hamlib インストール完了: $(/usr/local/bin/rigctl --version 2>&1 | head -1)" "Hamlib installed: $(/usr/local/bin/rigctl --version 2>&1 | head -1)"
else
    _m "Hamlib 4.7.2 既存: スキップ ($(/usr/local/bin/rigctl --version 2>&1 | head -1))" "Hamlib 4.7.2 already installed: skipped ($(/usr/local/bin/rigctl --version 2>&1 | head -1))"
fi

# api.py は ~/.local/bin/rigctld を最優先で使うため、古い版が残っていると 4.7.2 が使われない → 退避する
_LOCAL_RIGCTLD="$ME_HOME/.local/bin/rigctld"
if [ -x "$_LOCAL_RIGCTLD" ] && ! "$_LOCAL_RIGCTLD" --version 2>/dev/null | grep -q "4\.7\.2"; then
    for _b in rigctld rigctl; do
        [ -e "$ME_HOME/.local/bin/$_b" ] && mv -f "$ME_HOME/.local/bin/$_b" "$ME_HOME/.local/bin/$_b.old"
    done
    _rv="$("$ME_HOME/.local/bin/rigctld.old" --version 2>&1 | head -1)"
    _m "古い ~/.local/bin/rigctld を退避: rigctld.old ($_rv)" "Moved old ~/.local/bin/rigctld aside: rigctld.old ($_rv)"
fi

# ── Python venv + FastAPI ─────────────────────────────────────
# uvicorn の有無ではなく import できるかで判定（OS 更新で Python が上がると既存 venv は壊れる）
_VENV="$ME_HOME/fastapi"
if sudo -u "$ME" "$_VENV/bin/python3" -c "import fastapi, uvicorn, multipart, serial" > /dev/null 2>&1; then
    _m "Python venv 既存: パッケージ更新のみ" "Python venv exists: updating packages only"
    sudo -u "$ME" "$_VENV/bin/pip" install --quiet --upgrade fastapi uvicorn python-multipart pyserial
else
    if [ -d "$_VENV/bin" ]; then
        # --upgrade は api.py / .env など venv 内に置いたファイルを消さずに Python だけ更新する
        _m "=== Python venv が壊れているため修復中 ===" "=== Python venv is broken — repairing ==="
        sudo -u "$ME" python3 -m venv --upgrade "$_VENV"
    else
        _m "=== Python venv を作成中 ===" "=== Creating Python venv ==="
        sudo -u "$ME" python3 -m venv "$_VENV"
    fi
    sudo -u "$ME" "$_VENV/bin/pip" install --quiet fastapi uvicorn python-multipart pyserial
    _m "venv 準備完了: $_VENV" "venv ready: $_VENV"
fi

# ── Direwolf ビルド・インストール（未インストールの場合のみ）─
# apt 版 (/usr/bin/direwolf) があればそれを使う。サービスは下で実際のパスを指定する
if ! command -v direwolf > /dev/null 2>&1 && [ ! -x /usr/local/bin/direwolf ]; then
    _m "=== Direwolf をインストール中 ===" "=== Installing Direwolf ==="
    # まず apt 版を優先（Debian/Raspberry Pi OS では確実・高速）。ソースビルドは依存や
    # メモリ不足で失敗しやすく、失敗するとバイナリが無く direwolf.service が
    # status=203/EXEC で起動できない。apt が不可のときだけソースビルドにフォールバックする。
    if sudo apt-get install -y direwolf >/dev/null 2>&1 && command -v direwolf >/dev/null 2>&1; then
        _m "Direwolf を apt からインストール: $(command -v direwolf)" "Direwolf installed from apt: $(command -v direwolf)"
    else
        _m "apt 版が入らないためソースからビルドします" "apt package unavailable — building from source"
        cd "$ME_HOME"
        if [ -d direwolf ]; then
            _m "既存の direwolf ディレクトリを削除して再クローン" "Removing the existing direwolf directory and re-cloning"
            rm -rf direwolf
        fi
        git clone https://www.github.com/wb2osz/direwolf
        cd direwolf
        mkdir -p build && cd build
        cmake ..
        make -j4
        sudo make install
        sudo make install-conf
        cd "$ME_HOME"
    fi
    _m "Direwolf インストール完了" "Direwolf installed"
else
    _m "Direwolf 既存: スキップ ($(command -v direwolf || echo /usr/local/bin/direwolf))" "Direwolf already installed: skipped ($(command -v direwolf || echo /usr/local/bin/direwolf))"
fi
# サービスの ExecStart に使う実際のパス（自前ビルド /usr/local/bin を優先、なければ apt 版 /usr/bin）
if [ -x /usr/local/bin/direwolf ]; then
    DIREWOLF_BIN=/usr/local/bin/direwolf
else
    DIREWOLF_BIN=$(command -v direwolf || echo /usr/bin/direwolf)
fi
_m "Direwolf 使用バイナリ: $DIREWOLF_BIN" "Direwolf binary: $DIREWOLF_BIN"

# ── USB オーディオデバイス検出 ───────────────────────────────
# arecord -l からUSBオーディオのカード短縮名一覧を取得（mawk対応）
_usb_cards=$(arecord -l 2>/dev/null | awk '/USB Audio/{
    line=$0; sub(/.*card [0-9]+: /, "", line); sub(/[ \[,].*/, "", line); print line
}' | sort -u)
_card_count=$(echo "$_usb_cards" | grep -c . 2>/dev/null); _card_count=${_card_count:-0}

if [ "$_card_count" -eq 0 ]; then
    _m "警告: USB オーディオデバイスが見つかりません。CODEC をデフォルトとして使用します。" "Warning: no USB audio device found. Using CODEC as the default."
    _m "      無線機の USB ケーブルを接続してから再実行するか、後で .env を手動編集してください。" "      Connect the radio's USB cable and run again, or edit .env manually later."
    ALSA_CARD="CODEC"
elif [ "$_card_count" -eq 1 ]; then
    ALSA_CARD="$_usb_cards"
    _m "USB オーディオデバイスを自動検出: CARD=$ALSA_CARD" "USB audio device detected: CARD=$ALSA_CARD"
else
    echo ""
    _m "複数の USB オーディオデバイスが見つかりました。無線機に使用するものを選択してください:" "Multiple USB audio devices found. Choose the one used for the radio:"
    i=1
    for _c in $_usb_cards; do
        echo "  $i) $_c"
        i=$((i+1))
    done
    # 非対話環境（SSH自動実行・パイプ）では stdin が TTY でないため自動的に 1 を選択
    if [ ! -t 0 ]; then
        _m "非対話モード: 1 を自動選択します。" "Non-interactive mode: selecting 1 automatically."
        _sel=1
    else
        _t "番号を入力 [1]: " "Enter number [1]: "
        read _sel
        _sel=${_sel:-1}
        # 1以上かつ_card_count以下でなければ1にフォールバック
        if ! echo "$_sel" | grep -qE '^[0-9]+$' || [ "$_sel" -lt 1 ] || [ "$_sel" -gt "$_card_count" ]; then
            _m "無効な番号 ($_sel) — 1 を使用します。" "Invalid number ($_sel) — using 1."
            _sel=1
        fi
    fi
    ALSA_CARD=$(echo "$_usb_cards" | sed -n "${_sel}p")
    if [ -z "$ALSA_CARD" ]; then
        ALSA_CARD=$(echo "$_usb_cards" | head -1)
    fi
    _m "選択: CARD=$ALSA_CARD" "Selected: CARD=$ALSA_CARD"
fi
ALSA_DEV="plughw:CARD=${ALSA_CARD},DEV=0"
# 堅牢化: CARD 名が空/不正なら USB カード番号で plughw:N,0 にフォールバックし、
# ADEVICE が壊れた値(例: plughw:CARD=,DEV=0 や plughw:CARD)になって direwolf が
# 音声デバイスを開けず起動失敗する事態を防ぐ。
if [ -z "$ALSA_CARD" ] || [ "$ALSA_DEV" = "plughw:CARD=,DEV=0" ]; then
    _usb_num=$(arecord -l 2>/dev/null | awk '/USB Audio/{n=$2; sub(/:/,"",n); print n; exit}')
    _usb_num=${_usb_num:-0}
    ALSA_CARD="$_usb_num"
    ALSA_DEV="plughw:${_usb_num},0"
    _m "ALSA CARD 名検出に失敗 — カード番号でフォールバック: $ALSA_DEV" "Could not detect the ALSA card name — falling back to the card number: $ALSA_DEV"
fi

# ── Direwolf 設定ファイル（新規生成 or 既存の ADEVICE を自動修正）──
if [ ! -f "$ME_HOME/direwolf.conf" ]; then
    cat << EOF > "$ME_HOME/direwolf.conf"
ADEVICE null $ALSA_DEV
CHANNEL 0
MYCALL NOCALL
MODEM 1200
KISSPORT 8001
AGWPORT 8050
EOF
    _m "direwolf.conf 生成完了 (ADEVICE=$ALSA_DEV)" "direwolf.conf created (ADEVICE=$ALSA_DEV)"
else
    # 既存ファイルの ADEVICE を正しいデバイスに更新（MYCALL 等のユーザー設定は維持）
    if grep -q "^ADEVICE" "$ME_HOME/direwolf.conf"; then
        sed -i "s|^ADEVICE .*|ADEVICE null $ALSA_DEV|" "$ME_HOME/direwolf.conf"
    else
        sed -i "1s|^|ADEVICE null $ALSA_DEV\n|" "$ME_HOME/direwolf.conf"
    fi
    _m "direwolf.conf ADEVICE を自動更新: null $ALSA_DEV" "direwolf.conf ADEVICE updated: null $ALSA_DEV"
fi

# ── .env テンプレート生成（なければ）────────────────────────
mkdir -p "$ME_HOME/fastapi"
if [ ! -f "$ME_HOME/fastapi/.env" ]; then
    cat << EOF > "$ME_HOME/fastapi/.env"
# API Key 認証。設定する場合は下の行を有効にする
# API_KEY=your_secret_key_here
# ALSAオーディオデバイス（自動検出: setup_fastapi_radio.sh 実行時）
ALSA_CAPTURE=$ALSA_DEV
ALSA_PLAYBACK=$ALSA_DEV
EOF
    _m ".env 生成完了 (ALSA_CAPTURE=$ALSA_DEV)" ".env created (ALSA_CAPTURE=$ALSA_DEV)"
else
    # 既存 .env の ALSA_CAPTURE/ALSA_PLAYBACK を常に最新デバイスで上書き
    grep -v "^ALSA_CAPTURE=\|^ALSA_PLAYBACK=" "$ME_HOME/fastapi/.env" > /tmp/_env_tmp 2>/dev/null \
        && mv /tmp/_env_tmp "$ME_HOME/fastapi/.env"
    echo "ALSA_CAPTURE=$ALSA_DEV" >> "$ME_HOME/fastapi/.env"
    echo "ALSA_PLAYBACK=$ALSA_DEV" >> "$ME_HOME/fastapi/.env"
    _m ".env ALSA デバイスを更新: $ALSA_DEV" ".env ALSA device updated: $ALSA_DEV"
fi

# ── systemd サービスファイル ──────────────────────────────────
_m "=== systemd サービスファイルを更新中 ===" "=== Updating systemd service files ==="

sudo tee /etc/systemd/system/fastapi.service > /dev/null << EOF
[Unit]
Description=FastAPI Radio Control Service
After=network.target

[Service]
User=$ME
Group=$ME
WorkingDirectory=$ME_HOME/fastapi
EnvironmentFile=-$ME_HOME/fastapi/.env
ExecStart=$ME_HOME/fastapi/bin/uvicorn api:app --host 0.0.0.0 --port 8000
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
EOF

sudo tee /etc/systemd/system/fastapi-audio.service > /dev/null << EOF
[Unit]
Description=FastAPI Audio Streaming Service
After=network.target sound.target

[Service]
User=$ME
WorkingDirectory=$ME_HOME/fastapi
EnvironmentFile=-$ME_HOME/fastapi/.env
ExecStart=$ME_HOME/fastapi/bin/uvicorn api:app --host 0.0.0.0 --port 50000
Restart=always
RestartSec=3
KillMode=control-group

[Install]
WantedBy=multi-user.target
EOF

sudo tee /etc/systemd/system/direwolf.service > /dev/null << EOF
[Unit]
Description=Direwolf KISS TNC
After=sound.target network.target

[Service]
User=$ME
WorkingDirectory=$ME_HOME
ExecStart=$DIREWOLF_BIN -c $ME_HOME/direwolf.conf -t 0
Restart=always

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable direwolf fastapi fastapi-audio
_m "サービスファイル更新完了" "Service files updated"

# ── sudoers ──────────────────────────────────────────────────
# FastAPI/DireWolf service management (no password required)
echo "$ME ALL=(ALL) NOPASSWD: /bin/systemctl restart fastapi, /bin/systemctl restart fastapi-audio, /bin/systemctl restart webft8, /bin/systemctl restart direwolf, /bin/systemctl start direwolf, /bin/systemctl stop direwolf, /bin/systemctl daemon-reload, /usr/bin/systemctl restart fastapi, /usr/bin/systemctl restart fastapi-audio, /usr/bin/systemctl daemon-reload, /bin/mkdir, /usr/bin/tee" \
    | sudo tee /etc/sudoers.d/fastapi-restart > /dev/null
sudo chmod 0440 /etc/sudoers.d/fastapi-restart
# WireGuard setup — allows api.py to perform privileged network operations
# without a sudo password. This eliminates the need to send a sudo password
# over HTTP when using WireGuard Setup from the iOS/Android app.
echo "$ME ALL=(ALL) NOPASSWD: /usr/bin/apt-get, /usr/bin/python3, /usr/sbin/modprobe, /sbin/modprobe, /sbin/ip, /usr/sbin/ip, /usr/bin/wg-quick, /usr/sbin/wg-quick, /sbin/wg-quick" \
    | sudo tee /etc/sudoers.d/wireguard-setup > /dev/null
sudo chmod 0440 /etc/sudoers.d/wireguard-setup
_m "sudoers 設定完了" "sudoers configured"

# ── システム設定 ───────────────────────────────────────────────
sudo sed -i 's/#Storage=auto/Storage=persistent/' /etc/systemd/journald.conf 2>/dev/null || true
sudo systemctl restart systemd-journald
sudo usermod -aG dialout,audio,systemd-journal "$ME"
amixer -c "$ALSA_CARD" sset 'PCM' 100% 2>/dev/null || true
sudo alsactl store 2>/dev/null || true
_m "システム設定完了" "System configuration complete"

# ── api.py・webft8 セットアップ（create_api.sh を root で実行）─
echo ""
_m "=== api.py・webft8 セットアップ開始 ===" "=== api.py / webft8 setup started ==="
export SUDO_USER="$ME"
bash "$ME_HOME/create_api.sh"

# root で作成したファイルのオーナーを $ME に戻す
chown "$ME":"$ME" "$ME_HOME/fastapi/api.py"     2>/dev/null || true
chown "$ME":"$ME" "$ME_HOME/cw_bridge.py"       2>/dev/null || true
chown -R "$ME":"$ME" "$ME_HOME/webft8_static/"  2>/dev/null || true

# ── UpdatePi 相当: 最新版ファイルを適用 ──────────────────────
# create_api.sh は埋め込み旧版 api.py を書き込む。
# UpdatePi と同等になるよう、スクリプトと同じディレクトリの最新版で上書きする。
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
echo ""
_m "=== 最新版ファイルを適用中 ===" "=== Applying the latest files ==="

if [ -f "$SCRIPT_DIR/api.py" ]; then
    cp "$SCRIPT_DIR/api.py" "$ME_HOME/fastapi/api.py"
    chown "$ME":"$ME" "$ME_HOME/fastapi/api.py"
    _m "api.py         : 最新版を適用" "api.py         : latest version applied"
fi

if [ -f "$SCRIPT_DIR/server_webft8.py" ]; then
    cp "$SCRIPT_DIR/server_webft8.py" "$ME_HOME/webft8_static/web/server.py"
    chown "$ME":"$ME" "$ME_HOME/webft8_static/web/server.py"
    _m "server.py      : 最新版を適用" "server.py      : latest version applied"
fi

if [ -f "$SCRIPT_DIR/cw_bridge.py" ] && ! [ "$SCRIPT_DIR/cw_bridge.py" -ef "$ME_HOME/cw_bridge.py" ]; then
    cp "$SCRIPT_DIR/cw_bridge.py" "$ME_HOME/cw_bridge.py"
    chown "$ME":"$ME" "$ME_HOME/cw_bridge.py"
    _m "cw_bridge.py   : 最新版を適用" "cw_bridge.py   : latest version applied"
fi

# ── オンデマンドGUI: 常時CUI起動 + VNC接続時だけ X を起動 ──
# 無線サーバーはCPUリアルタイム性が重要なため既定はコンソール起動。
# GUIが必要な時だけ TigerVNC 仮想デスクトップ(X11)を手動起動して使う。
# Wayland非依存・lightdm不要。固定パスワードを焼き込み、Pi側での入力を不要にする。
# 第1引数でデスクトップ種別を選択: none(VNCなし) / xfce(既定) / pixel
VNC_DESKTOP="${1:-xfce}"
case "$VNC_DESKTOP" in
    none|off|no|"") VNC_DESKTOP="none" ;;
    pixel) VNC_DE_PKGS="raspberrypi-ui-mods"; VNC_DE_SESSION="startlxde-pi"; VNC_DE_CHECK="startlxde-pi" ;;
    *)     VNC_DESKTOP="xfce"; VNC_DE_PKGS="xfce4"; VNC_DE_SESSION="startxfce4"; VNC_DE_CHECK="startxfce4" ;;
esac
if [ "$VNC_DESKTOP" = "none" ]; then
echo ""
_m "=== VNC/デスクトップ: なし（インストールをスキップ。起動ターゲットも変更しない） ===" "=== VNC/desktop: none (install skipped; boot target unchanged) ==="
else
echo ""
_m "=== オンデマンドGUI (TigerVNC / デスクトップ=$VNC_DESKTOP) をセットアップ中 ===" "=== Setting up on-demand GUI (TigerVNC / desktop=$VNC_DESKTOP) ==="

# (a) グラフィカル起動が既定なら コンソール起動へ切替（Liteは元からCUIなので何もしない・可逆）
if command -v systemctl >/dev/null 2>&1; then
    if [ "$(systemctl get-default 2>/dev/null)" = "graphical.target" ]; then
        _m "  デスクトップ常時起動を検出 → コンソール起動へ切替" "  Always-on desktop detected → switching to console boot"
        sudo systemctl set-default multi-user.target
        for dm in lightdm gdm gdm3; do
            systemctl list-unit-files 2>/dev/null | grep -q "^$dm" && sudo systemctl disable "$dm" 2>/dev/null || true
        done
    else
        _m "  起動ターゲット: $(systemctl get-default 2>/dev/null)（変更なし）" "  Boot target: $(systemctl get-default 2>/dev/null) (unchanged)"
    fi
fi

# (b)-(e) デスクトップ/VNC の導入と設定は「バックグラウンドで」実行する。
#   理由: Pi Zero 2W など低速機では xfce4/raspberrypi-ui-mods の apt 導入に時間がかかり、
#   本体セットアップ(Hamlibビルド等)と合わせて SSH セッションを長時間占有し、
#   アプリ側がタイムアウトする。GUI 導入を detached(setsid+nohup) 化することで
#   本体セットアップは短時間で完了・SSH を解放し、GUI は Pi 側で継続導入される。
VNC_PASS="raspberry"
export ME ME_HOME VNC_DESKTOP VNC_DE_PKGS VNC_DE_SESSION VNC_DE_CHECK VNC_PASS
GUI_LOG="$ME_HOME/ondemand_gui_setup.log"

# クォート付きヒアドキュメント(<<'GUISCRIPT')で literal に書き出し、実行時に環境変数で展開する。
cat > /tmp/ondemand_gui.sh <<'GUISCRIPT'
#!/bin/bash
# On-demand GUI (TigerVNC + 選択DE) installer — runs detached (root).
set +e
echo "[on-demand-gui] start desktop=$VNC_DESKTOP"
# 共通土台
if ! command -v tigervncserver >/dev/null 2>&1; then
    apt install -y xserver-xorg xfonts-base dbus-x11 openbox lxterminal \
                   tigervnc-standalone-server tigervnc-common
fi
# 選択デスクトップ
if ! command -v "$VNC_DE_CHECK" >/dev/null 2>&1; then
    apt install -y $VNC_DE_PKGS
fi
# 新しいTigerVNC(Debian13/trixie等)は設定を ~/.config/tigervnc に置く。旧 ~/.vnc からの自動移行が
# headless環境で失敗し起動できないため、最初から ~/.config/tigervnc に作成し、旧 ~/.vnc は撤去して
# 移行を回避する（実機 Pi Zero 2W/trixie で起動成功を確認済みの構成）。
VNC_CFG="$ME_HOME/.config/tigervnc"
mkdir -p "$VNC_CFG"
# 固定パスワード(TigerVNC版 tigervncpasswd -f。RealVNC版 /usr/bin/vncpasswd は使わない)
printf '%s' "$VNC_PASS" | tigervncpasswd -f > "$VNC_CFG/passwd"
chmod 600 "$VNC_CFG/passwd"
# 接続時に起動するデスクトップ
cat > "$VNC_CFG/xstartup" <<XEOF
#!/bin/sh
unset SESSION_MANAGER DBUS_SESSION_BUS_ADDRESS
exec $VNC_DE_SESSION
XEOF
chmod +x "$VNC_CFG/xstartup"
# 旧 ~/.vnc があると起動時に移行を試みて失敗するため撤去
rm -rf "$ME_HOME/.vnc"
# 背景インストールは root 実行のため所有者を本ユーザーに戻す
chown -R "$ME":"$ME" "$ME_HOME/.config"
# オンデマンド systemd サービス。自動終了タイマーは付けない:
# -MaxDisconnectionTime/-MaxIdleTime は「未接続」を起動直後からカウントし、接続前にサーバが落ちて
# "connection refused" になる不具合があったため廃止。使い終わりは手動で stop して解放する。
cat > /etc/systemd/system/vncserver@.service <<SEOF
[Unit]
Description=TigerVNC virtual desktop for display %i
After=network.target
[Service]
Type=simple
User=$ME
WorkingDirectory=$ME_HOME
ExecStartPre=-/usr/bin/tigervncserver -kill :%i
ExecStart=/usr/bin/tigervncserver :%i -fg -geometry 1280x720 -depth 24 -localhost no
ExecStop=/usr/bin/tigervncserver -kill :%i
[Install]
WantedBy=multi-user.target
SEOF
systemctl daemon-reload
echo "[on-demand-gui] done. start: sudo systemctl start vncserver@1 ; VNC <IP>:5901 pass=$VNC_PASS"
GUISCRIPT
chmod +x /tmp/ondemand_gui.sh
setsid nohup bash /tmp/ondemand_gui.sh > "$GUI_LOG" 2>&1 < /dev/null &
chown "$ME":"$ME" "$GUI_LOG" 2>/dev/null || true
_m "  → デスクトップ/VNC はバックグラウンドで導入中（ログ: $GUI_LOG）" "  → Desktop/VNC is being installed in the background (log: $GUI_LOG)"
_m "    完了後: sudo systemctl start vncserver@1  → VNC <PiのIP>:5901 (パス: $VNC_PASS)" "    When done: sudo systemctl start vncserver@1  → VNC <Pi IP>:5901 (password: $VNC_PASS)"
sudo systemctl daemon-reload
_m "  GUIが必要な時: sudo systemctl start vncserver@1  → VNCで <PiのIP>:5901 (パス: $VNC_PASS)" "  When you need the GUI: sudo systemctl start vncserver@1  → VNC to <Pi IP>:5901 (password: $VNC_PASS)"
_m "  終了:          sudo systemctl stop  vncserver@1" "  To stop:       sudo systemctl stop  vncserver@1"
fi

# ── Rust ツールチェーン事前インストール（FT8 mfsk-decode ビルド用・バックグラウンド）──
# mfsk-decode は Rust でビルドする。ここで $ME 用に stable を“クリーンに”入れておくと、
# 初回 FT8 利用時(Update Pi→mfsk ビルド)の待ちが減り、中断による toolchain 破損
# (error: missing manifest in toolchain)も防げる。GUI 導入と同様、SSH セッションを
# 長時間占有してアプリがタイムアウトしないよう detached(setsid+nohup)で実行する。
RUST_LOG="$ME_HOME/rust_setup.log"
export ME ME_HOME
cat > /tmp/rust_setup.sh <<'RUSTEOF'
#!/bin/bash
set +e
echo "[rust-setup] start user=$ME home=$ME_HOME"
if [ ! -x "$ME_HOME/.cargo/bin/cargo" ]; then
    echo "[rust-setup] installing rustup (stable)..."
    sudo -u "$ME" -H bash -c 'curl --proto "=https" --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path'
fi
# stable toolchain を確実化：実際に rustc が動くか検証し、壊れていればクリーン再インストール。
sudo -u "$ME" -H bash -c '
  export PATH="$HOME/.cargo/bin:$PATH"
  rustup default stable 2>/dev/null
  if ! rustup run stable rustc --version >/dev/null 2>&1; then
    echo "[rust-setup] toolchain broken — reinstalling clean"
    rm -rf "$HOME/.rustup/toolchains"
    rustup toolchain install stable --no-self-update
    rustup default stable
  fi
  rustup run stable rustc --version'
echo "[rust-setup] done"
RUSTEOF
chmod +x /tmp/rust_setup.sh
# nice + ionice(idle) で最低優先度にして実行する。これをしないと、セットアップ直後に
# Rust のダウンロード/展開が CPU/IO を食い、rigctld の周波数ポーリングや Update Pi が
# 応答できず「接続はするが周波数が来ない / Update 失敗」になるため(その対策)。
_RUST_NICE="nice -n 19"
command -v ionice >/dev/null 2>&1 && _RUST_NICE="ionice -c 3 nice -n 19"
setsid nohup $_RUST_NICE bash /tmp/rust_setup.sh > "$RUST_LOG" 2>&1 < /dev/null &
chown "$ME":"$ME" "$RUST_LOG" 2>/dev/null || true
_m "  → Rust ツールチェーンを最低優先度でバックグラウンド準備中（ログ: $RUST_LOG）" "  → Preparing the Rust toolchain in the background at lowest priority (log: $RUST_LOG)"

# ── サービス起動 ──────────────────────────────────────────────
echo ""
_m "=== サービスを起動中 ===" "=== Starting services ==="
sudo systemctl restart fastapi fastapi-audio || true
sudo systemctl restart direwolf || true

echo ""
_m "=== セットアップ完了 ===" "=== Setup complete ==="
echo ""
_m "サービス状態確認:" "Service status:"
sudo systemctl is-active fastapi       && echo "  fastapi       : OK" || echo "  fastapi       : NG"
sudo systemctl is-active fastapi-audio && echo "  fastapi-audio : OK" || echo "  fastapi-audio : NG"
sudo systemctl is-active direwolf      && echo "  direwolf      : OK" || echo "  direwolf      : NG"
echo ""
_m "注意: グループ変更は再ログイン後に有効。" "Note: group changes take effect after logging in again."
_m "  sudo reboot  # 推奨" "  sudo reboot  # recommended"
