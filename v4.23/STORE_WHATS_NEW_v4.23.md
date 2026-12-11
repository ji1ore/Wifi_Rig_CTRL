# v4.23 ストア掲載用「新機能」/ Store "What's New"

Google Play / App Store の「新機能」欄にそのまま貼れる短文です（日本語・英語。各500文字以内）。
App Store（iOS）では、DeepCW の読みが出始めるのはデコード開始から約 12 秒後です（App Store 用の文は `AppStore_listing_v4.23.md` に別途あります）。

---

## 日本語（Google Play / App Store）

v4.23 — CW デコードのニューラル補完と Smart HAMLOG 連携の改善

・CW受信デコードにニューラル補完（DeepCW）を追加。DSPの読みをすぐ表示し、数秒後にDeepCWの読みで置き換えます。自信の低い文字は灰色で表示
・DSPデコードの改善（J・1・Rなどの読み違いを減らしました）
・メイン画面に選択中の相手（コールサイン・POTA/SOTA番号・名称）とクリアボタンを表示
・Smart HAMLOG連携の改善（送信結果の判定・接続テスト・送信間隔）
・URLスキーム wifirigctrl://setfreq に対応（SP2ALERTなど他アプリ・ブラウザから連携）
・Pi の更新は不要です

---

## English (Google Play / App Store)

v4.23 — Neural-assisted CW decoding and Smart HAMLOG improvements

- CW decode: added neural assist (DeepCW). The DSP copy shows at once and is replaced by DeepCW's copy a few seconds later; low-confidence text is gray.
- Better DSP decoding (fewer misreads of J, 1, R, etc.).
- The main screen shows the selected station (callsign, POTA/SOTA ref, name) with a clear button.
- Smart HAMLOG: better send-result check, connection test and pacing.
- Supports the wifirigctrl://setfreq URL scheme (link from SP2ALERT, other apps or a browser).
- No Pi update needed.
