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
# 20秒ごとにゲートウェイへ ping → 約5秒おきに3回続けて届かない時だけ nmcli 再接続、それが続けば brcmfmac を再ロード。
sudo tee /usr/local/bin/wifi-watchdog.sh >/dev/null <<'WDEOF'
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

# ── IC-7110 の定義を Hamlib に足す (v5.00) ────────────────────────────────
# Hamlib 4.7.2 は IC-7110 に未対応なので、ビルドの前に定義を足す(機種番号 3711 = この組み込み専用)。
# 今後の Hamlib が IC-7110 に対応したら何もしない(本家の定義をそのまま使う)。
# 途中で合わない所があれば元に戻し、IC-7110 なしで普通にビルドする。引数: Hamlib のソースのフォルダ
_add_ic7110() {
    local H="$1" f
    if grep -q "RIG_MODEL_IC7110" "$H/include/hamlib/riglist.h" 2>/dev/null; then
        _m "IC-7110 は Hamlib 本体が対応済みです" "This Hamlib already supports the IC-7110"; return 0
    fi
    for f in include/hamlib/riglist.h rigs/icom/icom.h rigs/icom/icom.c rigs/icom/ic7100.c; do cp -p "$H/$f" "$H/$f.orig7110" || return 1; done
    cat > "$H/rigs/icom/ic7110.c" <<'IC7110C'
/*
 *  Hamlib CI-V backend - description of IC-7110
 *  Local addition for Wifi_Rig_CTRL (JI1ORE), 2026-12-28. Based on ic7100.c (Hamlib 4.7.2).
 *  Command numbers are from Icom's "IC-7110 CI-V REFERENCE GUIDE". Included from ic7100.c.
 *
 *   This library is free software; you can redistribute it and/or
 *   modify it under the terms of the GNU Lesser General Public
 *   License as published by the Free Software Foundation; either
 *   version 2.1 of the License, or (at your option) any later version.
 */

#define IC7110_TX_MODES (RIG_MODE_SSB|RIG_MODE_CW|RIG_MODE_CWR|RIG_MODE_FM|RIG_MODE_RTTY|RIG_MODE_RTTYR|\
        RIG_MODE_PKTLSB|RIG_MODE_PKTUSB|RIG_MODE_PKTFM|RIG_MODE_DSTAR)
#define IC7110_AM_MODES (RIG_MODE_AM|RIG_MODE_PKTAM)
#define IC7110_RX_MODES (IC7110_TX_MODES|IC7110_AM_MODES|RIG_MODE_WFM)
#define IC7110_VFOS (RIG_VFO_A|RIG_VFO_B|RIG_VFO_MEM)
#define IC7110_VFO_OPS (RIG_OP_FROM_VFO|RIG_OP_TO_VFO|RIG_OP_CPY|RIG_OP_MCL|RIG_OP_XCHG|RIG_OP_TUNE)
#define IC7110_SCAN_OPS (RIG_SCAN_VFO|RIG_SCAN_MEM|RIG_SCAN_SLCT)

#define IC7110_FUNCS (RIG_FUNC_NB|RIG_FUNC_NR|RIG_FUNC_ANF|RIG_FUNC_TONE|RIG_FUNC_TSQL|RIG_FUNC_COMP|\
        RIG_FUNC_VOX|RIG_FUNC_SBKIN|RIG_FUNC_FBKIN|RIG_FUNC_VSC|RIG_FUNC_MN|RIG_FUNC_MON|RIG_FUNC_LOCK|\
        RIG_FUNC_TUNER|RIG_FUNC_RIT|RIG_FUNC_XIT|RIG_FUNC_TRANSCEIVE)
/* no RIG_FUNC_DUAL_WATCH: Hamlib sends 07 C0-C2 for it, the IC-7110 uses 16 59 */

#define IC7110_LEVELS (RIG_LEVEL_AF|RIG_LEVEL_RF|RIG_LEVEL_SQL|RIG_LEVEL_NR|RIG_LEVEL_NB|RIG_LEVEL_CWPITCH|\
        RIG_LEVEL_RFPOWER|RIG_LEVEL_MICGAIN|RIG_LEVEL_KEYSPD|RIG_LEVEL_COMP|RIG_LEVEL_BKINDL|\
        RIG_LEVEL_VOXGAIN|RIG_LEVEL_VOXDELAY|RIG_LEVEL_ANTIVOX|RIG_LEVEL_AGC|RIG_LEVEL_AGC_TIME|\
        RIG_LEVEL_PBT_IN|RIG_LEVEL_PBT_OUT|RIG_LEVEL_NOTCHF_RAW|RIG_LEVEL_ATT|RIG_LEVEL_PREAMP|\
        RIG_LEVEL_MONITOR_GAIN|RIG_LEVEL_USB_AF|RIG_LEVEL_RAWSTR|RIG_LEVEL_STRENGTH|RIG_LEVEL_SWR|\
        RIG_LEVEL_ALC|RIG_LEVEL_RFPOWER_METER|RIG_LEVEL_COMP_METER|RIG_LEVEL_VD_METER|RIG_LEVEL_ID_METER)

#define IC7110_PARMS (RIG_PARM_ANN|RIG_PARM_BEEP|RIG_PARM_BACKLIGHT|RIG_PARM_SCREENSAVER|RIG_PARM_TIME)

/* SET menu (1A 05) item numbers. They differ from the IC-7100 */
static struct cmdparams ic7110_extcmds[] =
{
    { {.s = RIG_PARM_ANN}, CMD_PARAM_TYPE_PARM, C_CTL_ANN, 0, SC_MOD_WR, 0, {0x00}, CMD_DAT_INT, 1 },
    { {.s = RIG_PARM_BEEP}, CMD_PARAM_TYPE_PARM, C_CTL_MEM, S_MEM_PARM, SC_MOD_RW, 2, {0x00, 0x31}, CMD_DAT_BOL, 1 },
    { {.s = RIG_PARM_BACKLIGHT}, CMD_PARAM_TYPE_PARM, C_CTL_MEM, S_MEM_PARM, SC_MOD_RW, 2, {0x01, 0x51}, CMD_DAT_LVL, 2 },
    { {.s = RIG_PARM_SCREENSAVER}, CMD_PARAM_TYPE_PARM, C_CTL_MEM, S_MEM_PARM, SC_MOD_RW, 2, {0x01, 0x54}, CMD_DAT_INT, 1 },
    { {.s = RIG_PARM_TIME}, CMD_PARAM_TYPE_PARM, C_CTL_MEM, S_MEM_PARM, SC_MOD_RW, 2, {0x01, 0x82}, CMD_DAT_TIM, 2 },
    { {.s = RIG_LEVEL_VOXDELAY}, CMD_PARAM_TYPE_LEVEL, C_CTL_MEM, S_MEM_PARM, SC_MOD_RW, 2, {0x04, 0x25}, CMD_DAT_INT, 1 },
    { {.s = RIG_LEVEL_USB_AF}, CMD_PARAM_TYPE_LEVEL, C_CTL_MEM, S_MEM_PARM, SC_MOD_RW, 2, {0x01, 0x12}, CMD_DAT_LVL, 2 },
    { {.s = RIG_FUNC_TRANSCEIVE}, CMD_PARAM_TYPE_FUNC, C_CTL_MEM, S_MEM_PARM, SC_MOD_RW, 2, {0x01, 0x36}, CMD_DAT_BOL, 1 },
    { {.s = RIG_PARM_NONE} }
};

static const struct icom_clock_cmds ic7110_clock_cmds = {
    .date_cmds = {0x01, 0x81}, .time_cmds = {0x01, 0x82}, .offset_cmds = {0x01, 0x86}
};

/* Meter scales from the CI-V reference guide (command 15). Po is a percentage of full power */
#define IC7110_STR_CAL { 3, { { 0, -54 }, { 120, 0 }, { 241, 60 } } }
#define IC7110_SWR_CAL { 5, { { 0, 1.0f }, { 48, 1.5f }, { 80, 2.0f }, { 120, 3.0f }, { 240, 6.0f } } }
#define IC7110_ALC_CAL { 2, { { 0, 0.0f }, { 120, 1.0f } } }
#define IC7110_PO_CAL { 4, { { 0, 0.0f }, { 143, 50.0f }, { 213, 100.0f }, { 255, 120.0f } } }
#define IC7110_COMP_CAL { 3, { { 0, 0.0f }, { 130, 15.0f }, { 210, 30.0f } } }
#define IC7110_VD_CAL { 3, { { 0, 0.0f }, { 13, 10.0f }, { 241, 16.0f } } }
#define IC7110_ID_CAL { 3, { { 0, 0.0f }, { 96, 10.0f }, { 241, 25.0f } } }

static const struct icom_priv_caps ic7110_priv_caps =
{
    0xBA,           /* default address */
    0,              /* 731 mode */
    0,              /* no XCHG */
    ic705_ts_sc_list,   /* same codes as the IC-705 */
    .agc_levels_present = 1,
    .agc_levels = {
        { .level = RIG_AGC_FAST, .icom_level = 1 },
        { .level = RIG_AGC_MEDIUM, .icom_level = 2 },
        { .level = RIG_AGC_SLOW, .icom_level = 3 },
        { .level = RIG_AGC_LAST, .icom_level = -1 },
    },
    .extcmds = ic7110_extcmds,
    .x25x26_always = 1,
    .x25x26_possibly = 1,
    .x1cx03_always = 1,
    .x1cx03_possibly = 1,
    .x1ax03_supported = 1,
    .mode_with_filter = 1,
    .data_mode_supported = 1,
    .clock_cmds = &ic7110_clock_cmds
};

#define IC7110_RX_RANGES { \
        {kHz(30), MHz(200) - 1, IC7110_RX_MODES, -1, -1, IC7110_VFOS, RIG_ANT_1|RIG_ANT_2}, \
        {MHz(400), MHz(470), IC7110_RX_MODES, -1, -1, IC7110_VFOS, RIG_ANT_2}, \
        RIG_FRNG_END }
#define IC7110_TX_RANGES(r) { \
        FRQ_RNG_HF(r, IC7110_TX_MODES, mW(500), W(100), IC7110_VFOS, RIG_ANT_1), \
        FRQ_RNG_HF(r, IC7110_AM_MODES, mW(125), W(25), IC7110_VFOS, RIG_ANT_1), \
        FRQ_RNG_6m(r, IC7110_TX_MODES, mW(500), W(100), IC7110_VFOS, RIG_ANT_1), \
        FRQ_RNG_6m(r, IC7110_AM_MODES, mW(125), W(25), IC7110_VFOS, RIG_ANT_1), \
        {kHz(70000), kHz(70500), IC7110_TX_MODES, mW(250), W(50), IC7110_VFOS, RIG_ANT_1}, /* EUR version only */ \
        FRQ_RNG_2m(r, IC7110_TX_MODES, mW(250), W(50), IC7110_VFOS, RIG_ANT_2), \
        FRQ_RNG_2m(r, IC7110_AM_MODES, mW(62.5), W(12.5), IC7110_VFOS, RIG_ANT_2), \
        FRQ_RNG_70cm(r, IC7110_TX_MODES, mW(250), W(50), IC7110_VFOS, RIG_ANT_2), \
        FRQ_RNG_70cm(r, IC7110_AM_MODES, mW(62.5), W(12.5), IC7110_VFOS, RIG_ANT_2), \
        RIG_FRNG_END }

struct rig_caps ic7110_caps =
{
    RIG_MODEL(RIG_MODEL_IC7110),
    .model_name = "IC-7110",
    .mfg_name =  "Icom",
    .version =  BACKEND_VER ".0",
    .copyright =  "LGPL",
    .status =  RIG_STATUS_ALPHA,
    .rig_type =  RIG_TYPE_TRANSCEIVER,
    .ptt_type =  RIG_PTT_RIG,
    .dcd_type =  RIG_DCD_RIG,
    .port_type =  RIG_PORT_SERIAL,
    .serial_rate_min =  4800,
    .serial_rate_max =  115200,
    .serial_data_bits =  8,
    .serial_stop_bits =  1,
    .serial_parity =  RIG_PARITY_NONE,
    .serial_handshake =  RIG_HANDSHAKE_NONE,
    .write_delay =  0,
    .post_write_delay =  0,
    .timeout =  1000,
    .retry =  3,
    .has_get_func =  IC7110_FUNCS,
    .has_set_func =  IC7110_FUNCS | RIG_FUNC_RESUME,
    .has_get_level =  IC7110_LEVELS,
    .has_set_level =  RIG_LEVEL_SET(IC7110_LEVELS),
    .has_get_parm =  IC7110_PARMS & ~RIG_PARM_ANN,
    .has_set_parm =  IC7110_PARMS,
    .level_gran =
    {
#define NO_LVL_KEYSPD
#define NO_LVL_CWPITCH
#include "level_gran_icom.h"
#undef NO_LVL_KEYSPD
#undef NO_LVL_CWPITCH
        [LVL_KEYSPD] = { .min = { .i = 6 }, .max = { .i = 48 }, .step = { .i = 1 } },
        [LVL_CWPITCH] = { .min = { .i = 300 }, .max = { .i = 900 }, .step = { .i = 5 } },
    },
    .ext_tokens = ic7100_tokens,
    .extlevels = icom_ext_levels,
    .extfuncs = icom_ext_funcs,
    .extparms = icom_ext_parms,
    .parm_gran =  {
        [PARM_BACKLIGHT] = {.min = {.f = 0.0f}, .max = {.f = 1.0f}, .step = {.f = 1.0f / 255.0f}},
        [PARM_BEEP] = {.min = {.i = 0}, .max = {.i = 1}, .step = {.i = 1}},
        [PARM_SCREENSAVER] = {.min = {.i = 0}, .max = {.i = 3}, .step = {.i = 1}},
        [PARM_TIME] = {.min = {.i = 0}, .max = {.i = 86399}, .step = {.i = 1}},
        [PARM_ANN] = {.min = {.i = 0}, .max = {.i = 2}, .step = {.i = 1}},
    },
    .ctcss_list =  common_ctcss_list,
    .dcs_list =  common_dcs_list,
    .preamp =   { 1, 2, RIG_DBLST_END, },
    .attenuator =   { 10, 20, RIG_DBLST_END, },     /* 10 dB: VHF/UHF, 20 dB: HF/50/70 MHz */
    .max_rit =  Hz(9999),
    .max_xit =  Hz(9999),
    .max_ifshift =  Hz(0),
    .agc_level_count = 3,
    .agc_levels = { RIG_AGC_FAST, RIG_AGC_MEDIUM, RIG_AGC_SLOW },
    .targetable_vfo = RIG_TARGETABLE_FREQ | RIG_TARGETABLE_MODE,
    .vfo_ops =  IC7110_VFO_OPS,
    .scan_ops =  IC7110_SCAN_OPS,
    .transceive =  RIG_TRN_RIG,
    .bank_qty =   0,
    .chan_desc_sz =  0,
    .chan_list =  { { 0, 99, RIG_MTYPE_MEM }, RIG_CHAN_END, },
    .rx_range_list1 =  IC7110_RX_RANGES,
    .tx_range_list1 =  IC7110_TX_RANGES(1),
    .rx_range_list2 =  IC7110_RX_RANGES,
    .tx_range_list2 =  IC7110_TX_RANGES(2),
    .tuning_steps =     {
        {IC7110_RX_MODES, 10},
        {IC7110_RX_MODES, 100},
        {IC7110_RX_MODES, 500},
        {IC7110_RX_MODES, kHz(1)},
        {IC7110_RX_MODES, kHz(5)},
        {IC7110_RX_MODES, kHz(6.25)},
        {IC7110_RX_MODES, kHz(8.33)},
        {IC7110_RX_MODES, kHz(9)},
        {IC7110_RX_MODES, kHz(10)},
        {IC7110_RX_MODES, kHz(12.5)},
        {IC7110_RX_MODES, kHz(20)},
        {IC7110_RX_MODES, kHz(25)},
        {IC7110_RX_MODES, kHz(50)},
        {IC7110_RX_MODES, kHz(100)},
        RIG_TS_END,
    },
    /* mode/filter list, remember: order matters! (same as the IC-7100) */
    .filters =     {
        {RIG_MODE_SSB | RIG_MODE_PKTLSB | RIG_MODE_PKTUSB, kHz(2.4)},
        {RIG_MODE_SSB | RIG_MODE_PKTLSB | RIG_MODE_PKTUSB, kHz(1.8)},
        {RIG_MODE_SSB | RIG_MODE_PKTLSB | RIG_MODE_PKTUSB, kHz(3)},
        {RIG_MODE_FM | RIG_MODE_PKTFM, kHz(10)},
        {RIG_MODE_FM | RIG_MODE_PKTFM, kHz(15)},
        {RIG_MODE_FM | RIG_MODE_PKTFM, kHz(7)},
        {RIG_MODE_CW | RIG_MODE_CWR | RIG_MODE_RTTY | RIG_MODE_RTTYR, Hz(500)},
        {RIG_MODE_CW | RIG_MODE_CWR | RIG_MODE_RTTY | RIG_MODE_RTTYR, Hz(250)},
        {RIG_MODE_CW | RIG_MODE_CWR, kHz(1.2)},
        {RIG_MODE_RTTY | RIG_MODE_RTTYR, kHz(2.4)},
        {RIG_MODE_AM | RIG_MODE_PKTAM, kHz(6)},
        {RIG_MODE_AM | RIG_MODE_PKTAM, kHz(3)},
        {RIG_MODE_AM | RIG_MODE_PKTAM, kHz(9)},
        {RIG_MODE_WFM, kHz(200)},
        {RIG_MODE_DSTAR, kHz(7)},
        RIG_FLT_END,
    },
    .str_cal = IC7110_STR_CAL,
    .swr_cal = IC7110_SWR_CAL,
    .alc_cal = IC7110_ALC_CAL,
    .rfpower_meter_cal = IC7110_PO_CAL,
    .comp_meter_cal = IC7110_COMP_CAL,
    .vd_meter_cal = IC7110_VD_CAL,
    .id_meter_cal = IC7110_ID_CAL,

    .priv = (void *)& ic7110_priv_caps,
    .rig_init =   icom_init,
    .rig_cleanup =   icom_cleanup,
    .rig_open =  icom_rig_open,
    .rig_close =  icom_rig_close,
    .cfgparams =  icom_cfg_params,
    .set_conf =  icom_set_conf,
    .get_conf =  icom_get_conf,
    .get_freq =  icom_get_freq,
    .set_freq =  icom_set_freq,
    .get_mode =  icom_get_mode,
    .set_mode =  icom_set_mode,
    .set_vfo =  icom_set_vfo,
    .get_ts =  icom_get_ts,
    .set_ts =  icom_set_ts,
    .set_rit =  icom_set_rit_new,
    .get_rit =  icom_get_rit_new,
    .set_xit =  icom_set_xit_new,
    .get_xit =  icom_get_rit_new,
    .get_func =  icom_get_func,
    .set_func =  icom_set_func,
    .get_level =  icom_get_level,
    .set_level =  icom_set_level,
    .set_ptt =  icom_set_ptt,
    .get_ptt =  icom_get_ptt,
    .set_rptr_shift =  icom_set_rptr_shift,
    .get_rptr_shift =  icom_get_rptr_shift,
    .set_rptr_offs =  icom_set_rptr_offs,
    .get_rptr_offs =  icom_get_rptr_offs,
    .set_ctcss_tone =  icom_set_ctcss_tone,
    .get_ctcss_tone =  icom_get_ctcss_tone,
    .set_ctcss_sql =  icom_set_ctcss_sql,
    .get_ctcss_sql =  icom_get_ctcss_sql,
    .set_dcs_sql =  icom_set_dcs_code,
    .get_dcs_sql =  icom_get_dcs_code,
    .set_parm =  icom_set_parm,
    .get_parm =  icom_get_parm,
    .set_ext_parm =  icom_set_ext_parm,
    .get_ext_parm =  icom_get_ext_parm,
    .set_ext_func =  icom_set_ext_func,
    .get_ext_func =  icom_get_ext_func,
    .set_mem =  icom_set_mem,
    .vfo_op =  icom_vfo_op,
    .scan =  icom_scan,
    .get_dcd =  icom_get_dcd,
    .decode_event =  icom_decode_event,
    .set_split_vfo = icom_set_split_vfo,
    .get_split_vfo =  icom_get_split_vfo,
    .set_split_freq = icom_set_split_freq,
    .get_split_freq = icom_get_split_freq,
    .set_split_mode = icom_set_split_mode,
    .get_split_mode = icom_get_split_mode,
    .set_powerstat = icom_set_powerstat,    /* write only */
    .send_morse = icom_send_morse,
    .stop_morse = icom_stop_morse,
    .wait_morse = rig_wait_morse,
    .set_clock = icom_set_clock,
    .get_clock = icom_get_clock,
    .hamlib_check_rig_caps = HAMLIB_CHECK_RIG_CAPS
};
IC7110C
    sed -i '/^#define RIG_MODEL_IC7100 /a #define RIG_MODEL_IC7110 RIG_MAKE_MODEL(RIG_ICOM, 711)' "$H/include/hamlib/riglist.h"
    sed -i '/^extern struct rig_caps ic7100_caps;/a extern struct rig_caps ic7110_caps;' "$H/rigs/icom/icom.h"
    sed -i 's/^\( *\)rig_register(&ic7100_caps);/&\n\1rig_register(\&ic7110_caps);/' "$H/rigs/icom/icom.c"
    printf '\n#include "ic7110.c"\n' >> "$H/rigs/icom/ic7100.c"
    if [ "$(grep -c RIG_MODEL_IC7110 "$H/include/hamlib/riglist.h")" = 1 ] \
        && [ "$(grep -c ic7110_caps "$H/rigs/icom/icom.h")" = 1 ] && [ "$(grep -c 'register(&ic7110_caps)' "$H/rigs/icom/icom.c")" = 1 ] \
        && ( cd "$H/rigs/icom" && ${CC:-gcc} -fsyntax-only -DHAVE_CONFIG_H -I../../include -I../../include/hamlib -I../../src -I../.. ic7100.c >/dev/null 2>&1 ); then
        _m "IC-7110 の定義を追加しました (機種番号 3711)" "Added the IC-7110 definition (model 3711)"
    else
        for f in include/hamlib/riglist.h rigs/icom/icom.h rigs/icom/icom.c rigs/icom/ic7100.c; do cp -p "$H/$f.orig7110" "$H/$f"; done
        _m "警告: IC-7110 の定義を追加できませんでした。IC-7110 なしで続けます" "Warning: could not add the IC-7110 definition. Continuing without it"
    fi
    return 0
}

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
    _add_ic7110 "$PWD"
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
