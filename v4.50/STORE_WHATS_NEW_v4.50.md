# v4.50 ストア掲載用「新機能」/ Store "What's New"

Google Play / App Store の「新機能」欄にそのまま貼れる短文です（日本語・英語。各500文字以内）。
CI-V の受信音と落ちる問題の修正は Android のみ、CW スキマーは iOS では新機能のため、ストアごとに分けています（`AppStore_listing_v4.50.md` にもあります）。

---

## 日本語（Google Play）

v4.50 — CW自動応答の改良

・CW自動応答：CQ後の呼び出し局をスキマーで一覧表示。タップで選択、自動では一番強い局へ
・CWスキマー：受信中の局の最後の文字を先に表示
・リグ・出力・アンテナ・天気の質問や締めに、文面の自局情報から返答（端末内の処理、有償AIなし）
・相手が打っている途中で返答しない／締めに E E／TU後すぐ次のCQ
・頭が欠けたコールや前局の締め直後の呼び出しに対応
・CI-V（Wi-Fi／Bluetooth）でCWデコード開始時に受信音が出ない問題を修正
・CWデコードの停止・再開でアプリが落ちることがある問題を修正
・Pi接続で、デコード中に受信音が途切れにくくなりました
・Pi API は 4.25 のまま（Update Pi 不要）

## 日本語（App Store）

・CWスキマー（新機能）：Sメーターのタップで帯域内の複数局を同時デコード
・CW自動応答：CQ後の呼び出し局をスキマーで一覧表示。タップで選択、自動では一番強い局へ
・CWスキマー：受信中の局の最後の文字を先に表示
・リグ・出力・アンテナ・天気の質問や締めに、文面の自局情報から返答（端末内の処理）
・相手が打っている途中で返答しない／締めに E E／TU後すぐ次のCQ
・頭が欠けたコールや前局の締め直後の呼び出しに対応
・Pi API は 4.25 のまま（Update Pi 不要）

---

## English (Google Play)

v4.50 — CW auto reply improvements

- CW auto reply: skimmer lists callers after CQ; tap one, or the strongest is answered
- CW skimmer: the tuned station's last characters appear sooner
- Answers rig/power/antenna/WX questions from your details, on-device
- Waits until they stop; closes with E E; next CQ right after TU
- Handles cut-off calls and a caller right after a closing
- CI-V (Wi-Fi/BT): fixed no RX audio when CW decode starts
- Fixed a decode crash; fewer RX audio drops via the Pi
- Pi API stays 4.25 (no Update Pi)

## English (App Store)

- New CW skimmer: tap the S-meter to decode several CW signals at once
- CW auto reply: skimmer lists callers after CQ; tap one, or the strongest is answered
- CW skimmer: the tuned station's last characters appear sooner
- Answers rig/power/antenna/WX questions from your details (on-device)
- Waits until they stop; closes with E E; next CQ right after TU
- Handles cut-off calls and a caller right after a closing
- Pi API stays 4.25 (no Update Pi)
