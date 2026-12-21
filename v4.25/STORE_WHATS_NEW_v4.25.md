# v4.25 ストア掲載用「新機能」/ Store "What's New"

Google Play / App Store の「新機能」欄にそのまま貼れる短文です（日本語・英語。各500文字以内）。
CW スキマーと F2A の修正は Android のみのため、App Store 用からは外しています（`AppStore_listing_v4.25.md` にもあります）。

---

## 日本語（Google Play）

v4.25 — CW自動応答・FT8の修正

・CW自動応答（RUN／HUNT）を追加：受信デコードを使い、CQ→レポート→TUや、呼び出し→レポート→TU 73 を自動で行います。確信が低いコールは部分コール＋?／QRZ?で聞き返します（運用者が見ている前提）
・UR 599 の前に相手のコールを入れる DX ボタン、水色コールの長押しで DX 欄へ
・CWスキマー：Sメーターのタップで帯域内の複数局を同時デコード
・QRT のスポットに赤いマーク
・FT8：Pi経由で次に進まないことがある問題を修正
・F2A送信が止まらないことがある問題を修正
・Pi API 4.25：アプリ更新後に Update Pi を実行

## 日本語（App Store）

・CW自動応答（RUN／HUNT）を追加：受信デコードを使い、CQ→レポート→TUや、呼び出し→レポート→TU 73 を自動で行います。確信が低いコールは部分コール＋?／QRZ?で聞き返します（運用者が見ている前提）
・UR 599 の前に相手のコールを入れる DX ボタン、水色コールの長押しで DX 欄へ
・QRT のスポットに赤いマーク
・FT8：Pi経由で次に進まないことがある問題を修正。CI-V直結は交信中に速い復号で次の送信文を決定
・Pi API 4.25：アプリ更新後に Update Pi を実行

---

## English (Google Play)

v4.25 — CW auto reply, FT8 fix

- New CW auto reply (RUN / HUNT): CQ -> report -> TU, or call -> report -> TU 73, from the decode. Uncertain calls are asked back with a partial call + ? or QRZ? (use while watching)
- DX button puts the other call before "UR 599"; long-press a cyan call to set the DX field
- CW skimmer: tap the S-meter to decode several signals at once
- Red mark on QRT spots
- FT8 via the Pi: fixed QSOs sometimes not moving on
- Fixed F2A TX sometimes not ending
- Pi API 4.25: run Update Pi after updating

## English (App Store)

- New CW auto reply (RUN / HUNT): from the received decode it runs CQ -> report -> TU, or call -> report -> TU 73. Uncertain calls are asked back with a partial call + ? or QRZ? (use while watching)
- DX button puts the other call before "UR 599"; long-press a cyan call to set the DX field
- Red mark on QRT spots
- FT8 via the Pi: fixed QSOs sometimes not moving on; CI-V direct decides the next message from the fast decoder during a QSO
- Pi API 4.25: run Update Pi after updating
