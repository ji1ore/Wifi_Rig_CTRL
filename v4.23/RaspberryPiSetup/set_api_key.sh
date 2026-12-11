#!/bin/bash
# v4.21: 表示言語 (アプリが WRC_LANG=en を渡すと英語。未指定は日本語)
case "${WRC_LANG:-ja}" in en*) _WRC_EN=1 ;; *) _WRC_EN=0 ;; esac
_m() { if [ "$_WRC_EN" = 1 ]; then echo "$2"; else echo "$1"; fi; }
_t() { if [ "$_WRC_EN" = 1 ]; then printf '%s' "$2"; else printf '%s' "$1"; fi; }
# API Key を設定・変更・削除するスクリプト
# 使い方:
#   bash set_api_key.sh           # 対話式でキー設定
#   bash set_api_key.sh mykey123  # 引数で直接指定
#   bash set_api_key.sh ""        # キーを空にして認証無効化

ME=${SUDO_USER:-$(whoami)}
ME_HOME=$(getent passwd "$ME" | cut -d: -f6)
ENV_FILE="$ME_HOME/fastapi/.env"

# .env ファイルが存在しない場合は作成
if [ ! -f "$ENV_FILE" ]; then
    mkdir -p "$(dirname "$ENV_FILE")"
    touch "$ENV_FILE"
fi

# キーを引数で受け取るか、対話式で入力
if [ $# -ge 1 ]; then
    NEW_KEY="$1"
else
    _m "現在の API Key:" "Current API key:"
    CURRENT=$(grep -E '^API_KEY=' "$ENV_FILE" | cut -d= -f2-)
    if [ -n "$CURRENT" ]; then
        echo "  $CURRENT"
    else
        _m "  (未設定 — 認証なし)" "  (not set — no authentication)"
    fi
    echo ""
    read -rp "$(_t "新しい API Key を入力 (空Enterで認証無効化): " "Enter a new API key (blank Enter disables auth): ")" NEW_KEY
fi

# .env に API_KEY を書き込む（既存行を置換、なければ追記）
if grep -qE '^#?API_KEY=' "$ENV_FILE" 2>/dev/null; then
    if [ -n "$NEW_KEY" ]; then
        sed -i "s|^#\?API_KEY=.*|API_KEY=$NEW_KEY|" "$ENV_FILE"
    else
        sed -i "s|^#\?API_KEY=.*|# API_KEY=|" "$ENV_FILE"
    fi
else
    if [ -n "$NEW_KEY" ]; then
        echo "API_KEY=$NEW_KEY" >> "$ENV_FILE"
    else
        echo "# API_KEY=" >> "$ENV_FILE"
    fi
fi

# 結果表示
if [ -n "$NEW_KEY" ]; then
    _m "API Key を設定しました: $NEW_KEY" "API key set: $NEW_KEY"
else
    _m "API Key を無効化しました (認証なし)" "API key disabled (no authentication)"
fi

# systemd サービスに EnvironmentFile が設定されていなければ追加
_RELOAD_NEEDED=0
for SVC in fastapi fastapi-audio; do
    DROP_DIR="/etc/systemd/system/${SVC}.service.d"
    DROP_FILE="${DROP_DIR}/env.conf"
    if [ ! -f "$DROP_FILE" ]; then
        sudo -n mkdir -p "$DROP_DIR" 2>/dev/null || sudo mkdir -p "$DROP_DIR"
        printf "[Service]\nEnvironmentFile=-%s/fastapi/.env\n" "$ME_HOME" \
            | (sudo -n tee "$DROP_FILE" > /dev/null 2>/dev/null || sudo tee "$DROP_FILE" > /dev/null)
        _m "drop-in 追加: $DROP_FILE" "drop-in added: $DROP_FILE"
        _RELOAD_NEEDED=1
    fi
done

if [ "$_RELOAD_NEEDED" = "1" ]; then
    sudo -n systemctl daemon-reload 2>/dev/null || sudo systemctl daemon-reload || true
fi
sudo -n systemctl restart fastapi 2>/dev/null || sudo systemctl restart fastapi || true
sudo -n systemctl restart fastapi-audio 2>/dev/null || sudo systemctl restart fastapi-audio || true
_m "サービス再起動完了。" "Service restarted."
