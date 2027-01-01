# Wifi_RIG_CTRL v5.05 リリースノート

**バージョン**: 5.05（Android versionCode 192 / iOS 5.05 (build 110) / Pi API 5.04（変更なし） / M5 4.21（変更なし））
**リリース日**: 2027-01-01

Android・iOS のアプリだけの更新です。Raspberry Pi 用のファイルは `v5.04`、M5・WireGuard・PDF マニュアルは `v5.02` フォルダのものを使ってください。

## Android（v5.04 からの変更点）
- CW 自動応答（HUNT）：相手がほかの局と交信している間は呼ばないようにしました。「73」などの締めを聞いて、交信の途中に割り込むことがありました。「DE 相手コール K」「QRZ?」「CQ」で受付に戻ったと判断します。締めのあいさつだけで終わったときは、その後が静かなら呼びます
- CW 自動応答（HUNT）：呼んだ後の返事を誰あてとみたか（自分・他局・迷い）を表示し、「自分あて」「他局あて」のボタンで直せるようにしました。「他局あて」は送信中でも止めて、待ちに戻ります
- CW 自動応答（HUNT）：「TU DEJA1ABC K」のように DE とコールがつながって読めても、受付の合図と分かるようにしました
- CW 自動応答（HUNT）：自局コールが少し崩れ、レポートがつながって読めた返事を、聞き直さずに受け取れるようにしました。他局のコールとレポートがつながった返事を、自分への返事と間違えることも減らしました
- CW 自動応答（HUNT）：受付の合図や自分へのレポートがはっきり読めたときは、DeepCW の読みを待たずに返します
- CW を受信している最中にメイン画面から別の画面へ移ると、まれにアプリが落ちる不具合を直しました
- Pi API は 5.04 のままです。v5.04 で Update Pi を済ませていれば、もう一度行う必要はありません。まだの場合は、アプリの更新後に Admin → Update Pi を実行してください

## iOS（v5.04 からの変更点）
- CW 自動応答（HUNT）：相手がほかの局と交信している間は呼ばないようにしました。「73」などの締めを聞いて、交信の途中に割り込むことがありました。「DE 相手コール K」「QRZ?」「CQ」で受付に戻ったと判断します。締めのあいさつだけで終わったときは、その後が静かなら呼びます
- CW 自動応答（HUNT）：呼んだ後の返事を誰あてとみたか（自分・他局・迷い）を表示し、「自分あて」「他局あて」のボタンで直せるようにしました。「他局あて」は送信中でも止めて、待ちに戻ります
- CW 自動応答（HUNT）：「TU DEJA1ABC K」のように DE とコールがつながって読めても、受付の合図と分かるようにしました
- CW 自動応答（HUNT）：自局コールが少し崩れ、レポートがつながって読めた返事を、聞き直さずに受け取れるようにしました。他局のコールとレポートがつながった返事を、自分への返事と間違えることも減らしました
- CW 自動応答（HUNT）：受付の合図や自分へのレポートがはっきり読めたときは、DeepCW の読みを待たずに返します
- APRS 設定の送信中に前の画面へ戻ったときや、FT8・プロファイル画面で続けて押したときに、アプリが落ちることがある不具合を直しました
- Pi API は 5.04 のままです。v5.04 で Update Pi を済ませていれば、もう一度行う必要はありません。まだの場合は、アプリの更新後に Admin → Update Pi を実行してください

---

# Wifi_RIG_CTRL v5.05 Release Notes

**Version**: 5.05 (Android versionCode 192 / iOS 5.05 (build 110) / Pi API 5.04 (unchanged) / M5 4.21 (unchanged))
**Release date**: 2027-01-01

This updates the Android and iOS apps only. Use the files in the `v5.04` folder for the Raspberry Pi, and those in `v5.02` for M5, WireGuard and the PDF manuals.

## Android (changes since v5.04)
- CW auto reply (HUNT): no longer calls while the DX station is working someone else. It used to cut in after hearing a closing such as "73". It calls on "DE <call> K", "QRZ?" or "CQ", or when the frequency stays quiet after a closing
- CW auto reply (HUNT): shows who the reply seems to be for (you, another station, or unsure), with FOR ME / NOT ME buttons to correct it. NOT ME also stops a transmission in progress and goes back to waiting
- CW auto reply (HUNT): a callsign run together with DE (such as "TU DEJA1ABC K") is recognised as an opening
- CW auto reply (HUNT): a reply with your call slightly garbled and the report run together is accepted without asking again. Replies to other stations whose call and report run together are less often mistaken for yours
- CW auto reply (HUNT): a clear opening or a clear report to you is answered without waiting for DeepCW
- Fixed a rare crash when leaving the main screen while receiving CW
- The Pi API stays at 5.04. If you already ran Update Pi for v5.04, you do not need to run it again. Otherwise run Admin -> Update Pi after updating the app

## iOS (changes since v5.04)
- CW auto reply (HUNT): no longer calls while the DX station is working someone else. It used to cut in after hearing a closing such as "73". It calls on "DE <call> K", "QRZ?" or "CQ", or when the frequency stays quiet after a closing
- CW auto reply (HUNT): shows who the reply seems to be for (you, another station, or unsure), with FOR ME / NOT ME buttons to correct it. NOT ME also stops a transmission in progress and goes back to waiting
- CW auto reply (HUNT): a callsign run together with DE (such as "TU DEJA1ABC K") is recognised as an opening
- CW auto reply (HUNT): a reply with your call slightly garbled and the report run together is accepted without asking again. Replies to other stations whose call and report run together are less often mistaken for yours
- CW auto reply (HUNT): a clear opening or a clear report to you is answered without waiting for DeepCW
- Fixed crashes that could occur when going back while APRS settings were being sent, or when tapping repeatedly on the FT8 or profile screen
- The Pi API stays at 5.04. If you already ran Update Pi for v5.04, you do not need to run it again. Otherwise run Admin -> Update Pi after updating the app
