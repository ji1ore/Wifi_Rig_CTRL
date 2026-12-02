#!/bin/bash
# v4.21: 表示言語 (アプリが WRC_LANG=en を渡すと英語。未指定は日本語)
case "${WRC_LANG:-ja}" in en*) _WRC_EN=1 ;; *) _WRC_EN=0 ;; esac
_m() { if [ "$_WRC_EN" = 1 ]; then echo "$2"; else echo "$1"; fi; }
_t() { if [ "$_WRC_EN" = 1 ]; then printf '%s' "$2"; else printf '%s' "$1"; fi; }
HAMLIB_VER="4.7.2"
PREFIX="$HOME/.local"
_m "=== Hamlib ${HAMLIB_VER} インストール開始 $(date) ===" "=== Hamlib ${HAMLIB_VER} install started $(date) ==="
_m "インストール先: ${PREFIX}" "Install prefix: ${PREFIX}"

# すでにインストール済みか確認
if "$PREFIX/bin/rigctld" --version 2>/dev/null | grep -qF "${HAMLIB_VER}"; then
    _m "Hamlib ${HAMLIB_VER} はすでにインストール済みです (${PREFIX})" "Hamlib ${HAMLIB_VER} is already installed (${PREFIX})"
    _m "=== 完了 ===" "=== DONE ==="
    exit 0
fi
if /usr/local/bin/rigctld --version 2>/dev/null | grep -qF "${HAMLIB_VER}"; then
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

# 512MB機(Zero 2W)は -j(nproc=4) だとスワップで逆に遅く/OOMになるため -j2 に抑える（1GB未満判定）
HJOBS=$(nproc); [ "$(awk '/MemTotal/{print $2}' /proc/meminfo 2>/dev/null || echo 999999)" -lt 1048576 ] && HJOBS=2
_m "=== コンパイル中 (${HJOBS} 並列) ===" "=== Compiling (${HJOBS} jobs) ==="
make -j"$HJOBS" && _m "make 完了" "make done" || { _m "エラー: make 失敗" "Error: make failed"; exit 1; }

_m "=== インストール中 (sudo 不要) ===" "=== Installing (no sudo needed) ==="
make install && _m "インストール完了" "Install complete" || { _m "エラー: make install 失敗" "Error: make install failed"; exit 1; }

INSTALLED=$("${PREFIX}/bin/rigctld" --version 2>/dev/null | head -1)
_m "インストール済み: ${INSTALLED}" "Installed: ${INSTALLED}"
_m "=== 完了 ===" "=== DONE ==="
