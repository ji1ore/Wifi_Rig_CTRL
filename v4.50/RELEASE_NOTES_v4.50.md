# Wifi_RIG_CTRL v4.50 リリースノート

**バージョン**: 4.50（Android versionCode 181 / iOS 4.50 (build 97) / M5 4.21（変更なし） / Pi API 4.25（変更なし））
**リリース日**: 2026-12-23

---

## Android
#### CW 自動応答
- CQ 後の呼び出し局の一覧：AUTO RUN で CQ の後に待つ間、帯域スキマーでも呼び出し局を1局ずつ読み、状態欄の下に強い順に並べます。タップでその局にレポートを送ります。何も操作しなければ一番強い局に返します（RIG CONNECT 画面で OFF にできます）
- 非定型な内容への返答：相手のリグ・出力・アンテナ・天気の質問や締めの挨拶を見分け、「文面」の自局の情報（空欄の項目は送らない）から返答します。送る前に確認するかどうかを RIG CONNECT 画面で選べます。端末内の処理だけで、有償の AI は使いません。デコードには関与しません
- 相手がまだ打っている途中で返答を始めないようにしました（最後の語だけでなく最後に受信した符号からも終わりを判定。弱い雑音の符号は数えません）
- 締めの文の最後に「E E」を付けます。TU の後は数秒待って次の CQ に移ります（その間に打ち始めた局には返します）
- 前の局の締め（TU 73 E E）のすぐ後に呼んできた局にも返します
- 頭の1文字が欠けたコール（FM で起きやすい）は DeepCW の読みを使い、自局コールの一部に ? が付いた聞き返し（I1OR? など）には自局コールを送り直します。DeepCW だけが読んだ雑音のようなコールは2回聞こえるまで使いません
- コールの訂正と確認（R／TU）が同時に来たときに、レポートを送り続けていた問題を修正
- AUTO RUN／AUTO HUNT の二重押しで CQ が二重に出ていた問題を修正

#### CW
- DeepCW の表示で、呼んできた局のコールを、同じ送信にあった自局コールに書き換えて表示することがあった問題を修正
- F2A（FM の CW）：送信の頭に 0.4 秒の無音を入れ、相手の VOX が戻るのを待ってから返答します
- CI-V（Wi-Fi／Bluetooth）で CW デコードを始めると、SPK が ON 表示なのに受信音が出なかった問題を修正
- Pi 接続で、CW デコード中に受信音が数秒途切れることがあった問題を改善（再生の余裕を増やし、デコーダへの受け渡しを再生と別の処理にした。受信音の遅れは約 0.15 秒増えます）
- CW デコードの停止・再開やモード切り替えのときに、アプリが落ちることがあった問題を修正（DeepCW・スキマーのモデルを推論中に閉じていた）
- CW スキマーの行を長押しで、その局のコールを DX 欄に入れる／AUTO HUNT を始める
- CW スキマー：受信中の局が送信をやめると、まだ確定していない最後の文字を薄紫で先に表示（DistillCW 0.4 の先出し。表示だけで、自動応答の判断には使いません）

#### Pi・M5
- Pi API は 4.25 のまま（Update Pi は不要）。mfsk-core は 0.18.0、M5 ファームウェアは 4.21 のまま

---

## iOS
#### CW 自動応答
- CQ 後の呼び出し局の一覧：AUTO RUN で CQ の後に待つ間、帯域スキマーでも呼び出し局を1局ずつ読み、状態欄の下に強い順に並べます。タップでその局にレポートを送ります。何も操作しなければ一番強い局に返します（RIG CONNECT 画面で OFF にできます）
- 非定型な内容への返答：相手のリグ・出力・アンテナ・天気の質問や締めの挨拶を見分け、「文面」の自局の情報（空欄の項目は送らない）から返答します。送る前に確認するかどうかを RIG CONNECT 画面で選べます。端末内の処理だけで、有償の AI は使いません。デコードには関与しません
- 相手がまだ打っている途中で返答を始めないようにしました（最後の語だけでなく最後に受信した符号からも終わりを判定。弱い雑音の符号は数えません）
- 締めの文の最後に「E E」を付けます。TU の後は数秒待って次の CQ に移ります（その間に打ち始めた局には返します）
- 前の局の締め（TU 73 E E）のすぐ後に呼んできた局にも返します
- 頭の1文字が欠けたコール（FM で起きやすい）は DeepCW の読みを使い、自局コールの一部に ? が付いた聞き返し（I1OR? など）には自局コールを送り直します。DeepCW だけが読んだ雑音のようなコールは2回聞こえるまで使いません
- コールの訂正と確認（R／TU）が同時に来たときに、レポートを送り続けていた問題を修正
- AUTO RUN／AUTO HUNT の二重押しで CQ が二重に出ていた問題を修正

#### CW
- DeepCW の表示で、呼んできた局のコールを、同じ送信にあった自局コールに書き換えて表示することがあった問題を修正
- F2A（FM の CW）：送信の頭に 0.4 秒の無音を入れ、相手の VOX が戻るのを待ってから返答します
- CW スキマー（新機能）：CW 画面の S メーターをタップで、帯域内の複数の CW 局を同時にデコード（DistillCW、端末内）。行のタップでその局へ、長押しで DX 欄へ入れる／AUTO HUNT。受信中の局が送信をやめると、まだ確定していない最後の文字を薄紫で先に表示（表示だけ）
- 非定型な内容のうち分類できないものは、対応機種では端末内の AI（Apple Intelligence）にも聞きます（通信なし）
- 英語表示で、SSTV 送信と固定 IP 設定のボタンが日本語のままだった問題を修正

#### Pi・M5
- Pi API は 4.25 のまま（Update Pi は不要）。mfsk-core は 0.18.0、M5 ファームウェアは 4.21 のまま

---

# Wifi_RIG_CTRL v4.50 Release Notes

**Version**: 4.50 (Android versionCode 181 / iOS 4.50 (build 97) / M5 4.21 (unchanged) / Pi API 4.25 (unchanged))
**Release date**: 2026-12-23

---

## Android
#### CW auto reply
- Caller list after CQ: in AUTO RUN, while it listens after each CQ, the band skimmer also decodes the callers one by one and lists them under the status line, strongest first. Tap one to send the report to it; if you do nothing, the strongest is answered (can be turned off on the RIG CONNECT screen)
- Non-standard replies: questions about your rig, power, antenna or weather and closing greetings are recognised and answered from your details on the TEXT screen (blank items are never sent). Choose on the RIG CONNECT screen whether to confirm before sending. Runs on the device only; no paid AI; takes no part in decoding
- It no longer starts replying while the other station is still sending (the end is judged from the last received element as well as the last word; weak noise elements do not count)
- Final messages end with "E E"; after TU it waits only a few seconds before the next CQ (a station that starts sending in that time is still answered)
- A station calling right after the previous station's closing (TU 73 E E) is answered
- Callsigns with a cut-off first letter (common on FM) use the DeepCW copy; a partial call of yours with ? (e.g. I1OR?) gets your call again; noise-like calls decoded only by DeepCW are not used until heard twice
- Fixed the report being repeated when a callsign correction and an acknowledgement (R / TU) came together
- Fixed CQ being sent twice when AUTO RUN / AUTO HUNT was pressed twice

#### CW
- Fixed the DeepCW display sometimes showing the caller's callsign as your own call that was in the same transmission
- F2A (CW on FM): 0.4 s of silence before each transmission, and the reply waits for the other station's VOX to drop
- CI-V (Wi-Fi / Bluetooth): fixed no RX audio from the phone when CW decode started, although SPK showed ON
- Pi connection: RX audio no longer drops out for a few seconds as easily during CW decode (more playback headroom; the decoder hand-off no longer runs on the playback thread; RX audio is about 0.15 s later)
- Fixed occasional crashes when stopping / restarting CW decode or changing mode (the DeepCW / skimmer model was closed during inference)
- Long-press a CW skimmer line to put its callsign in the DX field or start AUTO HUNT on it
- CW skimmer: when the tuned station stops sending, its last not-yet-final characters are shown early in light purple (DistillCW 0.4 peek; display only, not used by the auto reply)

#### Pi / M5
- Pi API stays 4.25 (no Update Pi). mfsk-core stays 0.18.0, M5 firmware stays 4.21

---

## iOS
#### CW auto reply
- Caller list after CQ: in AUTO RUN, while it listens after each CQ, the band skimmer also decodes the callers one by one and lists them under the status line, strongest first. Tap one to send the report to it; if you do nothing, the strongest is answered (can be turned off on the RIG CONNECT screen)
- Non-standard replies: questions about your rig, power, antenna or weather and closing greetings are recognised and answered from your details on the TEXT screen (blank items are never sent). Choose on the RIG CONNECT screen whether to confirm before sending. Runs on the device only; no paid AI; takes no part in decoding
- It no longer starts replying while the other station is still sending (the end is judged from the last received element as well as the last word; weak noise elements do not count)
- Final messages end with "E E"; after TU it waits only a few seconds before the next CQ (a station that starts sending in that time is still answered)
- A station calling right after the previous station's closing (TU 73 E E) is answered
- Callsigns with a cut-off first letter (common on FM) use the DeepCW copy; a partial call of yours with ? (e.g. I1OR?) gets your call again; noise-like calls decoded only by DeepCW are not used until heard twice
- Fixed the report being repeated when a callsign correction and an acknowledgement (R / TU) came together
- Fixed CQ being sent twice when AUTO RUN / AUTO HUNT was pressed twice

#### CW
- Fixed the DeepCW display sometimes showing the caller's callsign as your own call that was in the same transmission
- F2A (CW on FM): 0.4 s of silence before each transmission, and the reply waits for the other station's VOX to drop
- CW skimmer (new): tap the S-meter on the CW screen to decode several CW signals in the passband at once (DistillCW, on the device). Tap a line to move onto it; long-press to put it in the DX field or start AUTO HUNT; when the tuned station stops sending, its last not-yet-final characters are shown early in light purple (display only)
- Non-standard messages the classifier cannot handle also go to the on-device AI (Apple Intelligence) on supported devices (no network)
- Fixed the SSTV send and static-IP buttons staying in Japanese in the English UI

#### Pi / M5
- Pi API stays 4.25 (no Update Pi). mfsk-core stays 0.18.0, M5 firmware stays 4.21
