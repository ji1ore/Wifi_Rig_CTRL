# Wifi_RIG_CTRL v5.00 リリースノート

**バージョン**: 5.00（Android versionCode 182 / iOS 5.00 (build 100) / M5 4.21（変更なし） / Pi API 5.00）
**リリース日**: 2026-12-29

---

## Android
#### IC-7110
- Icom IC-7110 に対応しました（Pi 経由・CI-V 直結）。Hamlib がまだ IC-7110 に対応していないため、Pi 側に専用の定義を追加しています。Pi 経由で使うには、アプリ更新後に Update Pi と Update Hamlib を1回ずつ実行し、リグ一覧から IC-7110 を選んでください（CI-V アドレスは初期値の BA）
- VFO ボタンで MAIN／SUB を切り替えます（タップ）。長押しで MAIN と SUB の中身を入れ替えます。選んでいない側の周波数も表示し、リグ側で切り替えても追従します。SUB を使うにはリグのデュアルワッチを ON にしてください
- IC-7110 はスプリット時を除き MAIN でしか送信しないため、SUB を操作している間はアプリの PTT・CW 定型文・自動応答の送信を止めます（表示と違う周波数で送信しないため）
- D-STAR（DV）：コールサイン設定・受信コールの表示に対応。Pi 経由でも CI-V ブリッジは不要です
- IC-7110 対応は新しく、実機でまだ確認できていない機能があります。気づいた点があればお知らせください

#### FT8／FT4
- 送受信履歴：FT8 画面の「履歴」ボタンで、送受信したメッセージを期間を指定して見られます（端末に90日保存）
- 登録漏れの補完：RR73 まで進んだのにログに無い交信を履歴から探して、ログに登録できます
- 自動 QSO のログを、RR73 を送ったとき（または受けたとき）に記録するようにしました。相手の 73 を受信できないと残らないことがありました

#### CW
- 送信から受信への戻りを短縮：Pi 経由の定型文送信で、送信時間を符号の長さから正確に計算するようにしました。短い文で 1〜2.5 秒ほど長く「送信中」のままになることや、0 や 9 の多い文が途中で切れるおそれを解消しました
- BK-IN の長押しで、リグが受信に戻るまでの設定（フル／セミの短点数）を選べます（Pi 経由の Icom 機）
- FTX-1：Pi 経由で CW の定型文が送信されなかった問題を修正（リグの TEXT メモリー5 に書き込んで再生します。リグの BK-IN を ON にしてください）

#### D-STAR・ノイズ低減
- D-STAR の設定画面に「最新の一覧を取得」ボタンを追加：アイコムのページをアプリ内で開き、注意事項に同意してダウンロードすると、レピーター一覧をそのまま取り込みます。取り込んだ一覧の版も表示します
- レピーターを設定したとき、シフト方向（DUP）が正しくリグに入らず、シンプレックスなどになる問題を修正。設定後にリグから読み戻して結果に表示します（IC-7110）
- IC-7110 では、一覧からレピーターを選ぶだけで、周波数・DUP・R1／R2 をまとめて設定します。リグから読んだ DUP の方向を、メイン画面の周波数の右上に表示します
- IC-7110 の D-STAR で、PTT を離したあとにレピーター名などの表示が消え、受信コールやメッセージが出ないことがあった問題を修正
- レピーター一覧の読み込みを改善：D-STAR 以外の局を除き、ゲートウェイの無い局で R2 に誤った値が入らないようにしました
- NR（ノイズリダクション）は FM・D-STAR と FT8／FT4・RTTY の画面で自動で OFF にし、他のモードに戻すと元の設定に戻します。FT8／FT4・RTTY の画面を開くと CW デコードも OFF にします

#### 受信音・その他
- Pi 経由の受信音：スマホ回線や VPN で通信が揺らいだときの途切れを減らしました（約 0.6 秒ためて再生し、途切れたときは最大約 1.5 秒まで自動で増やします）
- 受信音が急に大きくなったとき、再生する音だけを一定の大きさに抑えるようにしました（普段の大きさの音とデコードには影響しません）
- PTT を離した直後に、話し終わりが切れることがあった問題を修正（Pi が最後まで再生してから送信を止めます。離してから送信が止まるまで 0.5〜1 秒ほどかかります）
- アンテナチューナーが使えないとき（つながっていない場合など）は、TUNER の表示を OFF に戻して知らせます
- CI-V 直結（Icom）で、FM レピーターのシフト方向と CW の送信周波数のずらしが正しく設定されない問題を修正
- RIG CONNECT 画面の選択リストで、アプリが落ちることがあった問題を修正

#### VPN（WireGuard）
- VPN の接続中に、約2分おきに 10〜15 秒ほど音や操作が止まることがある問題への対策：これから作る VPN 設定に PersistentKeepalive を入れないようにしました
- 既に VPN を設定済みの方は、WireGuard アプリのトンネルの編集で「持続的キープアライブ」の 25 を消して空欄にし、WireGuard を強制停止してから ON にし直してください（VPN の作り直しは不要）

#### Pi・M5
- Pi API を 5.00 に更新（アプリ更新後に Admin → Update Pi が必要）。mfsk-core は 0.18.0、M5 ファームウェアは 4.21 のまま
- 同じリグにつなぎ直したとき（2台目の端末からつないだときなど）、モード一覧から D-STAR や C4FM が消えることがあった問題を修正

---

## iOS
#### IC-7110
- Icom IC-7110 に対応しました（Pi 経由・CI-V 直結）。Hamlib がまだ IC-7110 に対応していないため、Pi 側に専用の定義を追加しています。Pi 経由で使うには、アプリ更新後に Update Pi と Update Hamlib を1回ずつ実行し、リグ一覧から IC-7110 を選んでください（CI-V アドレスは初期値の BA）
- VFO ボタンで MAIN／SUB を切り替えます（タップ）。長押しで MAIN と SUB の中身を入れ替えます。選んでいない側の周波数も表示し、リグ側で切り替えても追従します。SUB を使うにはリグのデュアルワッチを ON にしてください
- IC-7110 はスプリット時を除き MAIN でしか送信しないため、SUB を操作している間はアプリの PTT・CW 定型文・自動応答の送信を止めます（表示と違う周波数で送信しないため）
- D-STAR（DV）：コールサイン設定・受信コールの表示に対応。Pi 経由でも CI-V ブリッジは不要です
- IC-7110 対応は新しく、実機でまだ確認できていない機能があります。気づいた点があればお知らせください

#### FT8／FT4
- 送受信履歴：FT8 画面の「履歴」ボタンで、送受信したメッセージを期間を指定して見られます（端末に90日保存）
- 登録漏れの補完：RR73 まで進んだのにログに無い交信を履歴から探して、ログに登録できます
- 自動 QSO のログを、RR73 を送ったとき（または受けたとき）に記録するようにしました。相手の 73 を受信できないと残らないことがありました

#### CW
- 送信から受信への戻りを短縮：Pi 経由の定型文送信で、送信時間を符号の長さから正確に計算するようにしました。短い文で 1〜2.5 秒ほど長く「送信中」のままになることや、0 や 9 の多い文が途中で切れるおそれを解消しました
- BK-IN の長押しで、リグが受信に戻るまでの設定（フル／セミの短点数）を選べます（Pi 経由の Icom 機）
- FTX-1：Pi 経由で CW の定型文が送信されなかった問題を修正（リグの TEXT メモリー5 に書き込んで再生します。リグの BK-IN を ON にしてください）

#### D-STAR・ノイズ低減
- D-STAR の設定画面に「最新の一覧を取得」ボタンを追加：アイコムのページをアプリ内で開き、注意事項に同意してダウンロードすると、レピーター一覧をそのまま取り込みます。取り込んだ一覧の版も表示します
- レピーターを設定したとき、シフト方向（DUP）が正しくリグに入らず、シンプレックスなどになる問題を修正。設定後にリグから読み戻して結果に表示します（IC-7110）
- IC-7110 では、一覧からレピーターを選ぶだけで、周波数・DUP・R1／R2 をまとめて設定します。リグから読んだ DUP の方向を、メイン画面の周波数の右上に表示します
- IC-7110 の D-STAR で、PTT を離したあとにレピーター名などの表示が消え、受信コールやメッセージが出ないことがあった問題を修正
- レピーター一覧の読み込みを改善：D-STAR 以外の局を除き、ゲートウェイの無い局で R2 に誤った値が入らないようにしました
- NR（ノイズリダクション）は FM・D-STAR と FT8／FT4・RTTY の画面で自動で OFF にし、他のモードに戻すと元の設定に戻します。FT8／FT4・RTTY の画面を開くと CW デコードも OFF にします

#### 受信音・その他
- 受信音が急に大きくなったとき、再生する音だけを一定の大きさに抑えるようにしました（普段の大きさの音とデコードには影響しません）
- PTT を離した直後に、話し終わりが切れることがあった問題を修正（Pi が最後まで再生してから送信を止めます。離してから送信が止まるまで 0.5〜1 秒ほどかかります）
- アンテナチューナーが使えないとき（つながっていない場合など）は、TUNER の表示を OFF に戻して知らせます
- CI-V 直結（Icom）で、CW の送信周波数のずらしが正しく設定されない問題を修正
- アプリを入れ直した直後の起動で、iCloud の応答を待って止まることがあった問題を修正

#### VPN（WireGuard）
- VPN の接続中に、約2分おきに 10〜15 秒ほど音や操作が止まることがある問題への対策：これから作る VPN 設定に PersistentKeepalive を入れないようにしました
- 既に VPN を設定済みの方は、WireGuard アプリのトンネルの編集で「持続的キープアライブ」の 25 を消して空欄にし、トンネルを一度 OFF にしてから ON にし直してください（VPN の作り直しは不要）

#### Pi・M5
- Pi API を 5.00 に更新（アプリ更新後に Admin → Update Pi が必要）。mfsk-core は 0.18.0、M5 ファームウェアは 4.21 のまま
- 同じリグにつなぎ直したとき（2台目の端末からつないだときなど）、モード一覧から D-STAR や C4FM が消えることがあった問題を修正

---

# Wifi_RIG_CTRL v5.00 Release Notes

**Version**: 5.00 (Android versionCode 182 / iOS 5.00 (build 100) / M5 4.21 (unchanged) / Pi API 5.00)
**Release date**: 2026-12-29

---

## Android
#### IC-7110
- Added support for the Icom IC-7110 (via the Pi and over direct CI-V). Hamlib does not support the IC-7110 yet, so its own definition is added on the Pi. To use it via the Pi, run Update Pi and Update Hamlib once each after updating the app, then choose IC-7110 in the rig list (CI-V address: default BA)
- The VFO button selects MAIN / SUB (tap) and swaps their contents (long-press). The other band's frequency is shown too, and the display follows when you switch on the rig. Dualwatch must be ON on the rig to use SUB
- The IC-7110 transmits on MAIN only (except in split), so the app blocks PTT, CW text and auto-reply transmissions while SUB is selected, to avoid transmitting on a frequency other than the one shown
- D-STAR (DV): callsign settings and received callsigns are supported; the CI-V bridge is not needed, even via the Pi
- IC-7110 support is new and some functions have not been confirmed on a real rig yet. Please report anything you notice

#### FT8 / FT4
- Message history: the Hist button on the FT8 screen shows the messages sent and received for a period you choose (kept on the device for 90 days)
- Missing log entries: contacts that reached RR73 but are not in the log can be found in the history and added
- Auto QSOs are now logged when RR73 is sent or received. Previously a contact could be missing if the other station's final 73 was not received

#### CW
- Faster return to receive: for text sent via the Pi, the sending time is now calculated from the actual code length. Short messages no longer stay in "sending" for an extra 1 to 2.5 seconds, and messages with many 0s and 9s are no longer at risk of being cut off
- Long-press BK-IN to choose how quickly the rig returns to receive (full, or semi with a number of dits; Icom rigs via the Pi)
- FTX-1: fixed CW text not being transmitted via the Pi (it is written to the rig's TEXT memory 5 and played; turn BK-IN on)

#### D-STAR / noise reduction
- New "Get the latest list" button in the D-STAR settings: opens Icom Japan's page inside the app, and once you accept the terms and download the file, the repeater list is imported directly. The version of the imported list is shown
- Fixed the shift direction (duplex) not being set correctly when choosing a repeater, which left the rig in simplex, for example. The setting is now read back from the rig and shown (IC-7110)
- On the IC-7110, choosing a repeater from the list sets the frequency, duplex and R1/R2 in one step. The duplex direction read from the rig is shown at the upper right of the frequency on the main screen
- IC-7110 D-STAR: fixed the repeater line disappearing after releasing PTT, which could also hide received callsigns and messages
- Better repeater list import: entries other than D-STAR are skipped, and R2 no longer gets a wrong value for repeaters without a gateway
- NR (noise reduction) turns off automatically in FM and D-STAR and on the FT8/FT4 and RTTY screens, and returns to your setting in other modes. Opening the FT8/FT4 or RTTY screen also turns CW decoding off

#### RX audio / other
- RX audio via the Pi: fewer gaps when a mobile network or VPN is unsteady (about 0.6 s is buffered, automatically raised to at most about 1.5 s after a gap)
- When the received audio suddenly gets very loud, only the playback is held to a safe level (normal levels and decoding are not affected)
- Fixed the end of speech sometimes being cut off when PTT is released (transmission now stops after the Pi has played everything, about 0.5 to 1 second after release)
- If the antenna tuner cannot be used (for example, none is connected), TUNER goes back to OFF and the app tells you
- Direct CI-V (Icom): fixed the FM repeater shift direction and the CW TX offset not being set correctly
- Fixed an occasional crash in the selection lists on the RIG CONNECT screen

#### VPN (WireGuard)
- Audio and control could stop for 10 to 15 seconds about every 2 minutes over the VPN: new VPN configurations no longer include PersistentKeepalive
- If you already use the VPN: edit the tunnel in the WireGuard app, clear the 25 in "Persistent keepalive", then force-stop WireGuard and turn the tunnel on again (no need to set up the VPN again)

#### Pi / M5
- Pi API updated to 5.00 (run Admin -> Update Pi after updating the app). mfsk-core stays 0.18.0, M5 firmware stays 4.21
- Fixed D-STAR and C4FM sometimes missing from the mode list after reconnecting to the same rig (for example, from a second device)

---

## iOS
#### IC-7110
- Added support for the Icom IC-7110 (via the Pi and over direct CI-V). Hamlib does not support the IC-7110 yet, so its own definition is added on the Pi. To use it via the Pi, run Update Pi and Update Hamlib once each after updating the app, then choose IC-7110 in the rig list (CI-V address: default BA)
- The VFO button selects MAIN / SUB (tap) and swaps their contents (long-press). The other band's frequency is shown too, and the display follows when you switch on the rig. Dualwatch must be ON on the rig to use SUB
- The IC-7110 transmits on MAIN only (except in split), so the app blocks PTT, CW text and auto-reply transmissions while SUB is selected, to avoid transmitting on a frequency other than the one shown
- D-STAR (DV): callsign settings and received callsigns are supported; the CI-V bridge is not needed, even via the Pi
- IC-7110 support is new and some functions have not been confirmed on a real rig yet. Please report anything you notice

#### FT8 / FT4
- Message history: the Hist button on the FT8 screen shows the messages sent and received for a period you choose (kept on the device for 90 days)
- Missing log entries: contacts that reached RR73 but are not in the log can be found in the history and added
- Auto QSOs are now logged when RR73 is sent or received. Previously a contact could be missing if the other station's final 73 was not received

#### CW
- Faster return to receive: for text sent via the Pi, the sending time is now calculated from the actual code length. Short messages no longer stay in "sending" for an extra 1 to 2.5 seconds, and messages with many 0s and 9s are no longer at risk of being cut off
- Long-press BK-IN to choose how quickly the rig returns to receive (full, or semi with a number of dits; Icom rigs via the Pi)
- FTX-1: fixed CW text not being transmitted via the Pi (it is written to the rig's TEXT memory 5 and played; turn BK-IN on)

#### D-STAR / noise reduction
- New "Get the latest list" button in the D-STAR settings: opens Icom Japan's page inside the app, and once you accept the terms and download the file, the repeater list is imported directly. The version of the imported list is shown
- Fixed the shift direction (duplex) not being set correctly when choosing a repeater, which left the rig in simplex, for example. The setting is now read back from the rig and shown (IC-7110)
- On the IC-7110, choosing a repeater from the list sets the frequency, duplex and R1/R2 in one step. The duplex direction read from the rig is shown at the upper right of the frequency on the main screen
- IC-7110 D-STAR: fixed the repeater line disappearing after releasing PTT, which could also hide received callsigns and messages
- Better repeater list import: entries other than D-STAR are skipped, and R2 no longer gets a wrong value for repeaters without a gateway
- NR (noise reduction) turns off automatically in FM and D-STAR and on the FT8/FT4 and RTTY screens, and returns to your setting in other modes. Opening the FT8/FT4 or RTTY screen also turns CW decoding off

#### RX audio / other
- When the received audio suddenly gets very loud, only the playback is held to a safe level (normal levels and decoding are not affected)
- Fixed the end of speech sometimes being cut off when PTT is released (transmission now stops after the Pi has played everything, about 0.5 to 1 second after release)
- If the antenna tuner cannot be used (for example, none is connected), TUNER goes back to OFF and the app tells you
- Direct CI-V (Icom): fixed the CW TX offset not being set correctly
- Fixed the app sometimes stalling while waiting for iCloud on the first launch after a reinstall

#### VPN (WireGuard)
- Audio and control could stop for 10 to 15 seconds about every 2 minutes over the VPN: new VPN configurations no longer include PersistentKeepalive
- If you already use the VPN: edit the tunnel in the WireGuard app, clear the 25 in "Persistent keepalive", then turn the tunnel off and on again (no need to set up the VPN again)

#### Pi / M5
- Pi API updated to 5.00 (run Admin -> Update Pi after updating the app). mfsk-core stays 0.18.0, M5 firmware stays 4.21
- Fixed D-STAR and C4FM sometimes missing from the mode list after reconnecting to the same rig (for example, from a second device)
