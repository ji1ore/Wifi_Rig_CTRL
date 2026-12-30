# Wifi_RIG_CTRL v5.04 リリースノート

**バージョン**: 5.04（Android versionCode 191 / iOS 5.04 (build 109) / Pi API 5.04 / M5 4.21（変更なし））
**リリース日**: 2026-12-31

アプリの更新後に、Admin → Update Pi を実行してください（Raspberry Pi を使う場合）。M5・WireGuard・PDF マニュアルは `v5.02` フォルダのものを使ってください。

## Android（v5.03 からの変更点）
- NR（ノイズリダクション）：リグ本体の NR をアプリから操作するようにしました。ON／OFF と強さ（アイコム・FT-991 は 0〜15、FTX-1 は 1〜10）を変えられ、リグ側で変えた値も表示に反映します。CI-V 直結でも使えます。以前の 1〜5 段階の NR（Pi 側の処理）は廃止しました
- NR は、FT8／FT4・RTTY の画面を開くと自動で OFF になり、閉じると元に戻ります。FM・D-STAR での自動 OFF はやめました
- FTX-1・FT-991 の NR は、実機ではまだ確認していません
- 音量：メイン画面の Vol の右半分で、受信音を最大2倍まで増幅できるようにしました（急な大きい音は抑えます。デコードには影響しません）
- CW 自動応答：相手のコールを運用者が直せる「コール訂正」を追加しました（直して送り直す／直すだけ／直前のログを直す）。手で入力するか、画面に出ているコールから選べます
- CW 自動応答：自分から呼んだ交信（HUNT）で、相手が「73 TU EE」などで締めたら「TU 73 E E」を返すようにしました。相手が次の局へ移ったときは返しません
- CW 自動応答：返し始めるまでの時間を「文面」で選べるようにしました（自動、または 0.5〜5.0 秒）
- CW 自動応答：コールの一部が欠けたり切れたりして読めたときの判定と、5AN のような略したレポートの読み取りを改善しました
- CW 受信デコード：デコード中だけの NR（狭帯域フィルター）を廃止しました。ON のままだと受信音がこもっていました
- FT8／FT4（Pi 経由）：相手の返事が読めたら、ほかの局の復号を待たずに次の文へ進みます
- FT8／FT4（Pi 経由）：こちらの送信が始まった後に相手の 73 が復号できたら、送信を止めるか次の CQ に進みます。RR73 を3回送っても返事がなければ、交信成立として終えます
- Pi API を 5.04 に更新しました。アプリの更新後に Admin → Update Pi を実行してください（NR と FT8 の変更に必要。Update Hamlib は不要）。mfsk-core は 0.18.0、M5 ファームウェアは 4.21 のままです

## iOS（v5.03 からの変更点）
- NR（ノイズリダクション）：リグ本体の NR をアプリから操作するようにしました。ON／OFF と強さ（アイコム・FT-991 は 0〜15、FTX-1 は 1〜10）を変えられ、リグ側で変えた値も表示に反映します。CI-V 直結でも使えます。以前の 1〜5 段階の NR（Pi 側の処理）は廃止しました
- NR は、FT8／FT4・RTTY の画面を開くと自動で OFF になり、閉じると元に戻ります。FM・D-STAR での自動 OFF はやめました
- FTX-1・FT-991 の NR は、実機ではまだ確認していません
- CW 自動応答：相手のコールを運用者が直せる「コール訂正」を追加しました（直して送り直す／直すだけ／直前のログを直す）。手で入力するか、画面に出ているコールから選べます
- CW 自動応答：自分から呼んだ交信（HUNT）で、相手が「73 TU EE」などで締めたら「TU 73 E E」を返すようにしました。相手が次の局へ移ったときは返しません
- CW 自動応答：返し始めるまでの時間を「文面」で選べるようにしました（自動、または 0.5〜5.0 秒）
- CW 自動応答：コールの一部が欠けたり切れたりして読めたときの判定と、5AN のような略したレポートの読み取りを改善しました
- CW 受信デコード：デコード中だけの NR（狭帯域フィルター）を廃止しました。ON のままだと受信音がこもっていました
- CW 帯域幅の初期値を 200Hz から 500Hz に変えました。200Hz のまま使っていた場合も、一度だけ 500Hz に変わります
- FT8／FT4（Pi 経由）：相手の返事が読めたら、ほかの局の復号を待たずに次の文へ進みます
- FT8／FT4（Pi 経由）：こちらの送信が始まった後に相手の 73 が復号できたら、送信を止めるか次の CQ に進みます。RR73 を3回送っても返事がなければ、交信成立として終えます
- Pi API を 5.04 に更新しました。アプリの更新後に Admin → Update Pi を実行してください（NR と FT8 の変更に必要。Update Hamlib は不要）。mfsk-core は 0.18.0、M5 ファームウェアは 4.21 のままです

---

# Wifi_RIG_CTRL v5.04 Release Notes

**Version**: 5.04 (Android versionCode 191 / iOS 5.04 (build 109) / Pi API 5.04 / M5 4.21 (unchanged))
**Release date**: 2026-12-31

If you use a Raspberry Pi, run Admin -> Update Pi after updating the app. For M5, WireGuard and the PDF manuals, use the files in the `v5.02` folder.

## Android (changes since v5.03)
- NR (noise reduction) now controls the rig's own NR: ON/OFF and level (0-15 on Icom and the FT-991, 1-10 on the FTX-1). Changes made on the rig are shown too, and it also works over direct CI-V. The former 1-5 NR processed on the Pi has been removed
- NR turns off automatically on the FT8/FT4 and RTTY screens and is restored when you close them. It is no longer turned off in FM and D-STAR
- NR on the FTX-1 and FT-991 has not been tested on a real rig yet
- Volume: the right half of Vol on the main screen amplifies the received audio up to 2x (sudden loud sounds are limited; decoding is not affected)
- CW auto reply: added FIX CALL, so you can correct the other station's call yourself (correct and resend / correct only / correct the last log entry). Type it or pick one of the calls on screen
- CW auto reply (HUNT): when the other station closes with "73 TU EE" or similar, it now answers "TU 73 E E". It stays silent if they have already moved on
- CW auto reply: the wait before replying can be set under TEXT (Auto, or 0.5 to 5.0 seconds)
- CW auto reply: better handling of calls that are read incompletely or split up, and of shortened reports such as 5AN
- CW decode: removed the decode-time NR (narrow filter). It muffled the received audio when left on
- FT8/FT4 (via the Pi): moves on to the next message as soon as the other station's reply is decoded, without waiting for the rest
- FT8/FT4 (via the Pi): if the other station's 73 is decoded after your transmission has started, it stops or goes on to the next CQ. After three RR73s with no answer, the contact is closed as complete
- Pi API updated to 5.04. Run Admin -> Update Pi after updating the app (needed for the NR and FT8 changes; Update Hamlib is not needed). mfsk-core stays at 0.18.0 and the M5 firmware at 4.21

## iOS (changes since v5.03)
- NR (noise reduction) now controls the rig's own NR: ON/OFF and level (0-15 on Icom and the FT-991, 1-10 on the FTX-1). Changes made on the rig are shown too, and it also works over direct CI-V. The former 1-5 NR processed on the Pi has been removed
- NR turns off automatically on the FT8/FT4 and RTTY screens and is restored when you close them. It is no longer turned off in FM and D-STAR
- NR on the FTX-1 and FT-991 has not been tested on a real rig yet
- CW auto reply: added FIX CALL, so you can correct the other station's call yourself (correct and resend / correct only / correct the last log entry). Type it or pick one of the calls on screen
- CW auto reply (HUNT): when the other station closes with "73 TU EE" or similar, it now answers "TU 73 E E". It stays silent if they have already moved on
- CW auto reply: the wait before replying can be set under TEXT (Auto, or 0.5 to 5.0 seconds)
- CW auto reply: better handling of calls that are read incompletely or split up, and of shortened reports such as 5AN
- CW decode: removed the decode-time NR (narrow filter). It muffled the received audio when left on
- The default CW width is now 500 Hz instead of 200 Hz. If yours is still 200 Hz, it is changed to 500 Hz once
- FT8/FT4 (via the Pi): moves on to the next message as soon as the other station's reply is decoded, without waiting for the rest
- FT8/FT4 (via the Pi): if the other station's 73 is decoded after your transmission has started, it stops or goes on to the next CQ. After three RR73s with no answer, the contact is closed as complete
- Pi API updated to 5.04. Run Admin -> Update Pi after updating the app (needed for the NR and FT8 changes; Update Hamlib is not needed). mfsk-core stays at 0.18.0 and the M5 firmware at 4.21
