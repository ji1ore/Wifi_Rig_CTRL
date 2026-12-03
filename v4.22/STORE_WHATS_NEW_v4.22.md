# v4.22 ストア掲載用「新機能」/ Store "What's New"

Google Play / App Store の「新機能」欄にそのまま貼れる短文です（日本語・英語。各500文字以内）。

---

## 日本語（Google Play / App Store）

v4.22 — Raspberry Pi に接続できなくなる問題の修正

・Pi に接続できなくなる（接続が 10 秒でタイムアウトする）問題を修正しました。RTTY 受信の切断・再接続を繰り返すと Pi のサーバースレッドが詰まる不具合で、修正は Pi 側（api.py）です
・Pi API を 4.22 に更新します（Admin → Update Pi が必要。更新するまでバージョン不一致の警告が表示されます）
・アプリ側の機能変更はありません

---

## English (Google Play / App Store)

v4.22 — Fix for the app no longer connecting to the Raspberry Pi

- Fixed connections to the Pi timing out after 10 seconds. Repeated RTTY RX disconnects/reconnects could stall the Pi's server threads; the fix is on the Pi side (api.py).
- Pi API 4.22: run Admin → Update Pi (a version-mismatch warning shows until the Pi is updated).
- No functional changes in the app itself.
