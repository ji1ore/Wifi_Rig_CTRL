#!/bin/bash
# v4.21: 表示言語 (アプリが WRC_LANG=en を渡すと英語。未指定は日本語)
case "${WRC_LANG:-ja}" in en*) _WRC_EN=1 ;; *) _WRC_EN=0 ;; esac
_m() { if [ "$_WRC_EN" = 1 ]; then echo "$2"; else echo "$1"; fi; }
_t() { if [ "$_WRC_EN" = 1 ]; then printf '%s' "$2"; else printf '%s' "$1"; fi; }
HAMLIB_VER="4.7.2"
PREFIX="$HOME/.local"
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

_m "=== Hamlib ${HAMLIB_VER} インストール開始 $(date) ===" "=== Hamlib ${HAMLIB_VER} install started $(date) ==="
_m "インストール先: ${PREFIX}" "Install prefix: ${PREFIX}"

# すでにインストール済みか確認
# (IC-7110 の定義が入っていない 4.7.2 は、定義を足して作り直す)
_has_ic7110() { "$1/bin/rigctl" -l 2>/dev/null | grep -q " IC-7110 "; }
if "$PREFIX/bin/rigctld" --version 2>/dev/null | grep -qF "${HAMLIB_VER}" && _has_ic7110 "$PREFIX"; then
    _m "Hamlib ${HAMLIB_VER} はすでにインストール済みです (${PREFIX})" "Hamlib ${HAMLIB_VER} is already installed (${PREFIX})"
    _m "=== 完了 ===" "=== DONE ==="
    exit 0
fi
if [ ! -x "$PREFIX/bin/rigctld" ] && /usr/local/bin/rigctld --version 2>/dev/null | grep -qF "${HAMLIB_VER}" && _has_ic7110 /usr/local; then
    _m "Hamlib ${HAMLIB_VER} はすでにインストール済みです (/usr/local)" "Hamlib ${HAMLIB_VER} is already installed (/usr/local)"
    _m "=== 完了 ===" "=== DONE ==="
    exit 0
fi

_m "=== 依存パッケージをインストール中 ===" "=== Installing dependencies ==="
sudo -n apt-get -o DPkg::Lock::Timeout=120 install -y \
    build-essential libtool autoconf automake libusb-dev pkg-config \
    && _m "依存パッケージ OK" "Dependencies OK" || _m "警告: 依存パッケージ一部失敗" "Warning: some dependencies failed"

_m "=== ソースをダウンロード中 ===" "=== Downloading sources ==="
cd /tmp
rm -rf hamlib-${HAMLIB_VER} hamlib-${HAMLIB_VER}.tar.gz
wget --progress=dot:mega --tries=3 --timeout=60 \
    "https://github.com/Hamlib/Hamlib/releases/download/${HAMLIB_VER}/hamlib-${HAMLIB_VER}.tar.gz" \
    && _m "ダウンロード完了" "Download complete" || { _m "エラー: ダウンロード失敗" "Error: download failed"; exit 1; }
tar tf hamlib-${HAMLIB_VER}.tar.gz > /dev/null 2>&1 \
    && _m "tarball 確認 OK" "tarball OK" || { _m "エラー: tarball が壊れています" "Error: the tarball is corrupt"; exit 1; }
tar xf hamlib-${HAMLIB_VER}.tar.gz && _m "展開完了" "Extracted" || { _m "エラー: 展開失敗" "Error: extraction failed"; exit 1; }
cd hamlib-${HAMLIB_VER}

_m "=== configure 中 ===" "=== Running configure ==="
mkdir -p "${PREFIX}/bin" "${PREFIX}/lib"
./configure --disable-static --without-cxx-binding --prefix="${PREFIX}" \
    LDFLAGS="-Wl,-rpath,${PREFIX}/lib" \
    && _m "configure 完了" "configure done" || { _m "エラー: configure 失敗" "Error: configure failed"; exit 1; }

_add_ic7110 "$PWD"

# 512MB機(Zero 2W)は -j(nproc=4) だとスワップで逆に遅く/OOMになるため -j2 に抑える（1GB未満判定）
HJOBS=$(nproc); [ "$(awk '/MemTotal/{print $2}' /proc/meminfo 2>/dev/null || echo 999999)" -lt 1048576 ] && HJOBS=2
_m "=== コンパイル中 (${HJOBS} 並列) ===" "=== Compiling (${HJOBS} jobs) ==="
make -j"$HJOBS" && _m "make 完了" "make done" || { _m "エラー: make 失敗" "Error: make failed"; exit 1; }

_m "=== インストール中 (sudo 不要) ===" "=== Installing (no sudo needed) ==="
make install && _m "インストール完了" "Install complete" || { _m "エラー: make install 失敗" "Error: make install failed"; exit 1; }

INSTALLED=$("${PREFIX}/bin/rigctld" --version 2>/dev/null | head -1)
_m "インストール済み: ${INSTALLED}" "Installed: ${INSTALLED}"
_m "=== 完了 ===" "=== DONE ==="
