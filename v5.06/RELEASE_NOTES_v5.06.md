# Wifi_RIG_CTRL v5.06 リリースノート

**バージョン**: 5.06（Android versionCode 193 / iOS 5.06 (build 111) / Pi API 5.06 / M5 4.21（変更なし））
**リリース日**: 2027-01-02

M5・WireGuard・PDF マニュアルは `v5.02` フォルダのものを使ってください。

## Android・iOS（v5.05 からの変更点）
- CW 自動応答（HUNT）：「CQ … K」「TU DE 相手コール K」「PSE K」を聞いたら、約0.5秒で呼ぶようにしました。次々に交信する局では、静かになるのを待つ間に次の局の番になり、呼べないことがありました
- CW 自動応答（HUNT）：「CQPOTADEJA1ABC」のように語がつながって読めても、「JA1A BC /2」のようにコールが切れて読めても、CQ や受付の合図と相手局が分かるようにしました
- CW 自動応答（HUNT）：相手の CQ の後に、ほかの局が先に呼び始めていたら、重ねて送らずに次の受付を待ちます
- CW 自動応答（HUNT）：音の高さでも相手局とほかの局を見分けます。相手局が自分のコールを打った時の高さを覚え、8Hz 以上違う信号はほかの局とみなします。同じ高さで呼ぶ局は、これまでどおり文字で判断します
- CW 自動応答：返事とレポートの判定に、DSP と DeepCW の両方の読みを使うようにしました。RUN では、ほかの局どうしの交信を自分への返事と取り違えることを減らしました
- CW 送信画面：CQ・UR・TU などの送信ボタンを長押しすると、送る文を直せるようにしました。POTA・JCC を ON にして番号が空のときは、画面で知らせます
- SSTV：使うときは CW デコード（DEC）を自動で OFF にします。ON のままだと送信が途切れることがありました
- SSTV（Pi 経由）：送信中に画像が途切れることがある問題、受信が 99% のまま止まって見える問題、Robot36・Martin の受信画像の処理を直しました
- Android：CW デコード中の受信音が、調査用の録音として端末内に自動で残り続けていたのをやめました（最大約2時間分。端末の外には送っていません）。「直前60秒を保存」の操作は今までどおり使えます
- Pi 経由の受信音が約7秒途切れることがある問題を直しました。Pi の Wi-Fi 見張りが、ルーターの応答が1回抜けただけで、使用中の Wi-Fi をつなぎ直していました（Update Pi で直ります）
- Pi API を 5.06 に更新しました。アプリの更新後に Admin → Update Pi を実行してください（受信音と SSTV の修正に必要。Update Hamlib は不要）。mfsk-core は 0.18.0、M5 ファームウェアは 4.21 のままです

---

# Wifi_RIG_CTRL v5.06 Release Notes

**Version**: 5.06 (Android versionCode 193 / iOS 5.06 (build 111) / Pi API 5.06 / M5 4.21 (unchanged))
**Release date**: 2027-01-02

Use the files in the `v5.02` folder for M5, WireGuard and the PDF manuals.

## Android and iOS (changes since v5.05)
- CW auto reply (HUNT): calls about 0.5 s after "CQ ... K", "TU DE <call> K" or "PSE K". With stations that work callers back to back, it used to wait for silence and miss its turn
- CW auto reply (HUNT): finds the CQ or opening and the DX call even when words run together ("CQPOTADEJA1ABC") or a call is split up ("JA1A BC /2")
- CW auto reply (HUNT): if another station has already started calling after the CQ, it waits for the next opening instead of transmitting on top
- CW auto reply (HUNT): also tells stations apart by pitch. It remembers the pitch of the DX station when they send their own call, and treats signals 8 Hz or more away as other stations. Stations calling on exactly the same pitch are still judged by the text
- CW auto reply: uses both the DSP and DeepCW copy to judge replies and reports. In RUN, contacts between other stations are less often mistaken for a reply to you
- CW TX screen: long-press a send button (CQ, UR, TU and so on) to edit its text. When POTA or JCC is ON but the number is empty, the screen tells you
- SSTV: CW decode (DEC) is turned OFF automatically. Leaving it ON could interrupt transmission
- SSTV (via the Pi): fixed transmissions that could break up, reception that seemed stuck at 99%, and the processing of received Robot36 and Martin images
- Android: received audio is no longer recorded automatically on the phone while CW decode is on. Up to about 2 hours had been kept for troubleshooting; it was never sent off the phone. Saving the last 60 seconds yourself still works as before
- Receive audio via the Pi could drop for about 7 seconds. The Pi's Wi-Fi watchdog reconnected a working link after a single missed reply from the router (fixed by Update Pi)
- The Pi API is now 5.06. After updating the app, run Admin -> Update Pi (needed for the receive audio and SSTV fixes; Update Hamlib is not needed). mfsk-core stays at 0.18.0 and the M5 firmware at 4.21
