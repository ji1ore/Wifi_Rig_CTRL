# Wifi_RIG_CTRL v5.02 リリースノート

**バージョン**: 5.02（Android versionCode 187 / iOS 5.02 (build 106) / M5 4.21（変更なし） / Pi API 5.02）
**リリース日**: 2026-12-29

v5.01 は公開していません。v5.00 からの変更点です。

---

## Android
#### CW の打鍵
- 新しい打鍵の方法「リグの USB へ直接」：CAT とは別の USB ポートの RTS／DTR で CW を打鍵できます（Pi 経由。PC キーイング）。Wifi_Rig_CW Server が無くてもパドルで打てます。FTX-1F（RTS）で動作を確認しています
- CI-V 直結でも、パドルで CW を打てるようにしました。打鍵だけを Wi-Fi モードの Wifi_Rig_CW Server へ直接送ります（Pi 不要。接続先はキーヤー欄で指定）
- F2A Keyer Link（USB の電鍵インターフェース。頒布準備中）に対応しました。Pi 経由では CW の打鍵に、FM・D-STAR では F2A に使えます。CI-V 直結の FM では Link とアプリだけで打てます。キーヤーの種類（自動／縦振れ電鍵／Iambic A／Iambic B）はメイン画面で選べます
- Wifi_Rig_CW クライアント Ver1.44（ATOM S3 Lite／Chain DualKey）と USB でつながります。iPhone・iPad も USB ケーブルで使えます（ファームは GitHub の ji1ore/Wifi_Rig_CW と M5Burner で順次公開）
- メイン画面のキーヤー欄から、打鍵に使う Pi のポートを選べるようにしました。リグで使用中のポートが分かり、選んだ後に使えるかどうかを表示します。打鍵の方法・ポート・バッファ（BLE Delay）は、プロファイルごとに保存します
- アプリ内マニュアルに「CW の接続方法」を追加しました（方法の選び方、機器ごとの手順、外出先での遅れの調整、困ったとき）。PDF 版も GitHub に置いています

#### CW 自動応答・受信デコード
- レポートの交換中は、相手が BK／K で渡してくるのを待ってから返すようにしました。文の途中で返すことや、「5NNBK」のようにつながった語や後ろの雑音のために返事が遅れることを減らしました
- HUNT：相手のコールが途中で切れて読まれても（JK1AZ と T/1 など）、つなげて対象局と分かるようにしました。「TU E E」の締めの後にも呼びます。閉局（CL）のときは呼びません
- FT8（CI-V 直結）：送信を始めた後に相手の応答が読めたら、同じ送信枠の中で次の文に出し直します（FT8 は 2.5 秒、FT4 は 1 秒まで。Pi 経由は対応済み）。送信が次の受信に食い込んで、返事を聞き逃すことがあった問題も直しました
- チューナー：リグに機能がない、またはつながっていないときは、操作したときに画面に表示します
- CW 受信デコードに「ノイズレベル」を追加しました（初期値 OFF）。デコード欄の NL から設定すると、それより弱い音はデコードせず、信号がないときに意味のない文字が並ぶのを減らせます。設定はプロファイルごとに保存します

#### 変調入力（アイコム機）
- アイコム機の変調入力（MOD Input）を自動で切り替えられるようにしました（設定画面のスイッチ。初期値は OFF）。リグのメニューで設定し直す必要がなくなります
- Pi 経由では、接続中は音声＝MIC+USB、データ＝USB にします。通信が 30 秒途絶えると、Pi が変調入力を接続前の設定に戻します
- CI-V の Wi-Fi／LAN 直結では、アプリから音声や F2A を送る間だけ音声側を Wi-Fi にします。切り替えられないときは、無変調の電波を出さないよう送信を止めます
- 対象：IC-705 / IC-905 / IC-9700 / IC-7610 / IC-7300MK2 / IC-7110（IC-7300 は Pi 経由のみ）。Bluetooth の CI-V と他社機では何も変えません
- 「終了」ボタンを付けました。変調入力を接続前の設定に戻してから切断し、戻ったかどうかを表示します（戻すのは自動切り替えが ON のとき）

#### Main／Sub 機（FTX-1・IC-7110・IC-9700・IC-7610）
- 周波数の右下に「DW ON／OFF」ボタンを付けました。リグの2波受信（デュアルワッチ）を切り替えます。OFF にすると MAIN だけになり、SUB の音と表示が消えます
- FTX-1 などの VFO ボタンは、Main ⇔ Sub の切り替えになりました（以前は Main → M/S → S/M）
- IC-9700・IC-7610：Pi 経由で周波数が表示されない問題を修正し、Main／Sub の切り替えに対応しました（実機では未確認）

#### 不具合の修正
- CI-V（Wi-Fi）：アプリを強制終了した後などに、再接続できないことがあった問題を修正
- Pi 経由：ダイアログを閉じるたびに CW の中継を起動し直し、しばらく打鍵が届かなくなることがあった問題を修正

#### Pi・M5
- Pi API を 5.02 に更新（アプリ更新後に Admin → Update Pi が必要）。Update Hamlib は不要です（v5.00 で IC-7110 用に実行していない場合を除く）。mfsk-core は 0.18.0、M5 ファームウェアは 4.21 のまま
- Update Pi で、CW の打鍵を中継するプログラム（cw_bridge.py）も更新するようにしました

---

## iOS
#### CW の打鍵
- 新しい打鍵の方法「リグの USB へ直接」：CAT とは別の USB ポートの RTS／DTR で CW を打鍵できます（Pi 経由。PC キーイング）。Wifi_Rig_CW Server が無くてもパドルで打てます。FTX-1F（RTS）で動作を確認しています
- CI-V 直結でも、パドルで CW を打てるようにしました。打鍵だけを Wi-Fi モードの Wifi_Rig_CW Server へ直接送ります（Pi 不要。接続先はキーヤー欄で指定）
- F2A Keyer Link（USB の電鍵インターフェース。頒布準備中）に対応しました。Pi 経由では CW の打鍵に、FM・D-STAR では F2A に使えます。CI-V 直結の FM では Link とアプリだけで打てます。キーヤーの種類（自動／縦振れ電鍵／Iambic A／Iambic B）はメイン画面で選べます
- Wifi_Rig_CW クライアント Ver1.44（ATOM S3 Lite／Chain DualKey）と USB でつながります。iPhone・iPad も USB ケーブルで使えます（ファームは GitHub の ji1ore/Wifi_Rig_CW と M5Burner で順次公開）
- メイン画面のキーヤー欄から、打鍵に使う Pi のポートを選べるようにしました。リグで使用中のポートが分かり、選んだ後に使えるかどうかを表示します。打鍵の方法・ポート・バッファ（BLE Delay）は、プロファイルごとに保存します
- アプリ内マニュアルに「CW の接続方法」を追加しました（方法の選び方、機器ごとの手順、外出先での遅れの調整、困ったとき）。PDF 版も GitHub に置いています

#### CW 自動応答・受信デコード
- レポートの交換中は、相手が BK／K で渡してくるのを待ってから返すようにしました。文の途中で返すことや、「5NNBK」のようにつながった語や後ろの雑音のために返事が遅れることを減らしました
- HUNT：相手のコールが途中で切れて読まれても（JK1AZ と T/1 など）、つなげて対象局と分かるようにしました。「TU E E」の締めの後にも呼びます。閉局（CL）のときは呼びません
- FT8（CI-V 直結）：送信を始めた後に相手の応答が読めたら、同じ送信枠の中で次の文に出し直します（FT8 は 2.5 秒、FT4 は 1 秒まで。Pi 経由は対応済み）。送信が次の受信に食い込んで、返事を聞き逃すことがあった問題も直しました
- チューナー：リグに機能がない、またはつながっていないときは、操作したときに画面に表示します
- FT8（CI-V 直結・iOS）：返信文の宛先と送信元が逆になる、R 付きレポートを認識しない、RR73 に 73 を返さない問題を修正
- CW 受信デコードに「ノイズレベル」を追加しました（初期値 OFF）。デコード欄の NL から設定すると、それより弱い音はデコードせず、信号がないときに意味のない文字が並ぶのを減らせます。設定はプロファイルごとに保存します

#### 変調入力（アイコム機）
- アイコム機の変調入力（MOD Input）を自動で切り替えられるようにしました（設定画面のスイッチ。初期値は OFF）。リグのメニューで設定し直す必要がなくなります
- Pi 経由では、接続中は音声＝MIC+USB、データ＝USB にします。通信が 30 秒途絶えると、Pi が変調入力を接続前の設定に戻します
- CI-V の Wi-Fi／LAN 直結では、アプリから音声や F2A を送る間だけ音声側を Wi-Fi にします。切り替えられないときは、無変調の電波を出さないよう送信を止めます
- 対象：IC-705 / IC-905 / IC-9700 / IC-7610 / IC-7300MK2 / IC-7110（IC-7300 は Pi 経由のみ）。Bluetooth の CI-V と他社機では何も変えません
- 「終了」ボタンを付けました。変調入力を接続前の設定に戻してから切断し、戻ったかどうかを表示します（戻すのは自動切り替えが ON のとき）

#### Main／Sub 機（FTX-1・IC-7110・IC-9700・IC-7610）
- 周波数の右下に「DW ON／OFF」ボタンを付けました。リグの2波受信（デュアルワッチ）を切り替えます。OFF にすると MAIN だけになり、SUB の音と表示が消えます
- FTX-1 などの VFO ボタンは、Main ⇔ Sub の切り替えになりました（以前は Main → M/S → S/M）
- IC-9700・IC-7610：Pi 経由で周波数が表示されない問題を修正し、Main／Sub の切り替えに対応しました（実機では未確認）

#### Pi・M5
- Pi API を 5.02 に更新（アプリ更新後に Admin → Update Pi が必要）。Update Hamlib は不要です（v5.00 で IC-7110 用に実行していない場合を除く）。mfsk-core は 0.18.0、M5 ファームウェアは 4.21 のまま
- Update Pi で、CW の打鍵を中継するプログラム（cw_bridge.py）も更新するようにしました

---

## 実機での確認について
リグの USB へ直接打鍵する方法は、FTX-1F（RTS）で確認しています。FTX-1F 以外の機種と、CI-V 直結でスマホから Wifi_Rig_CW Server へ打鍵する方法は、まだ実機で確認できていません。CI-V 直結で確実に使いたい場合は、Wifi_Rig_CW 同士を Wi-Fi でつなぐ方法（マニュアルの方法 F）があります。Wifi_Rig_CW クライアント Ver1.44（ATOM S3 Lite／Chain DualKey）は、スマホに USB でつないでリグから送信できることを確認しています。最初はダミーロードで試してください。

---

# Wifi_RIG_CTRL v5.02 Release Notes

**Version**: 5.02 (Android versionCode 187 / iOS 5.02 (build 106) / M5 4.21 (unchanged) / Pi API 5.02)
**Release date**: 2026-12-29

v5.01 was not released. These are the changes since v5.00.

---

## Android
#### CW keying
- New keying method "Direct to the rig's USB": key CW with RTS or DTR on a USB port other than the CAT port (via the Pi, PC keying). You can use a paddle without a Wifi_Rig_CW Server. Confirmed on the FTX-1F (RTS)
- Paddle keying in CW now works over direct CI-V too. Only the keying is sent straight to a Wifi_Rig_CW Server in Wi-Fi mode (no Pi; set its address in the keyer area)
- Added support for the F2A Keyer Link (a USB key interface, not on sale yet). Use it for CW via the Pi, and for F2A in FM and D-STAR. In FM over direct CI-V, the Link and the app are all you need. The keyer type (Auto / Straight key / Iambic A / Iambic B) can be chosen on the main screen
- Connects over USB to the Wifi_Rig_CW client Ver1.44 (ATOM S3 Lite / Chain DualKey). iPhone and iPad work over a USB cable too (the firmware will be released on GitHub, ji1ore/Wifi_Rig_CW, and M5Burner)
- The Pi port used for keying can be chosen from the keyer area of the main screen. Ports in use by the rig are marked, and the app shows whether the chosen port works. The keying method, port and buffer (BLE Delay) are saved for each profile
- Added "Connecting a key for CW" to the in-app manual (choosing a method, steps for each device, evening out delays away from home, troubleshooting). PDF versions are on GitHub

#### CW auto reply and decode
- During the report exchange, the app now waits for the other station to hand over with BK or K before replying. It replies mid-message less often, and is no longer delayed by run-together words ("5NNBK") or noise after BK
- HUNT: a target call that is read in pieces (such as JK1AZ and T/1) is now joined and recognised. The app also calls after a closing "TU E E", but not when the station is closing down (CL)
- FT8 (direct CI-V): if the other station's answer is decoded after transmission has started, the app switches to the next message within the same period (up to 2.5 s for FT8, 1 s for FT4; already available via the Pi). Transmissions no longer run into the next receive period, which could miss the reply
- Tuner: a message is shown when you operate it and the rig has no tuner function or the tuner is not connected
- Added a "Noise level" for CW decode (off by default). Set it from NL in the decode area; weaker audio is not decoded, so fewer meaningless characters appear when there is no signal. Saved for each profile

#### MOD Input (Icom rigs)
- The MOD Input of Icom rigs can be switched automatically (a switch on the settings screen, off by default), so you no longer need to change it in the rig's menu
- Via the Pi: voice = MIC+USB and data = USB while connected. If there is no contact for 30 seconds, the Pi restores the MOD Input to what it was before connecting
- Direct CI-V over Wi-Fi / LAN: voice is set to Wi-Fi only while the app sends voice or F2A. If it cannot be switched, the app does not transmit, to avoid an unmodulated signal
- Supported: IC-705 / IC-905 / IC-9700 / IC-7610 / IC-7300MK2 / IC-7110 (IC-7300 via the Pi only). Nothing is changed over Bluetooth CI-V or on other brands
- Added an "End" button. It restores the MOD Input to what it was before connecting, then disconnects, and shows whether that worked (only when automatic switching is on)

#### Main/Sub rigs (FTX-1, IC-7110, IC-9700, IC-7610)
- Added a "DW ON/OFF" button below the frequency. It turns dual receive (Dualwatch) on or off on the rig; when off, SUB is neither heard nor shown
- On the FTX-1 and similar rigs the VFO button now switches between Main and Sub (it used to cycle Main, M/S, S/M)
- IC-9700 / IC-7610: fixed the frequency not being shown via the Pi, and added Main/Sub switching (not yet confirmed on real rigs)

#### Fixes
- CI-V (Wi-Fi): fixed reconnecting sometimes failing, for example after the app was force-closed
- Via the Pi: fixed the CW relay restarting every time a dialog was closed, which stopped keying for a while

#### Pi and M5
- Pi API updated to 5.02 (run Admin -> Update Pi after updating the app). Update Hamlib is not needed (unless you use the IC-7110 and did not run it for v5.00). mfsk-core stays at 0.18.0 and the M5 firmware at 4.21
- Update Pi now also updates the program that relays CW keying (cw_bridge.py)

---

## iOS
#### CW keying
- New keying method "Direct to the rig's USB": key CW with RTS or DTR on a USB port other than the CAT port (via the Pi, PC keying). You can use a paddle without a Wifi_Rig_CW Server. Confirmed on the FTX-1F (RTS)
- Paddle keying in CW now works over direct CI-V too. Only the keying is sent straight to a Wifi_Rig_CW Server in Wi-Fi mode (no Pi; set its address in the keyer area)
- Added support for the F2A Keyer Link (a USB key interface, not on sale yet). Use it for CW via the Pi, and for F2A in FM and D-STAR. In FM over direct CI-V, the Link and the app are all you need. The keyer type (Auto / Straight key / Iambic A / Iambic B) can be chosen on the main screen
- Connects over USB to the Wifi_Rig_CW client Ver1.44 (ATOM S3 Lite / Chain DualKey). iPhone and iPad work over a USB cable too (the firmware will be released on GitHub, ji1ore/Wifi_Rig_CW, and M5Burner)
- The Pi port used for keying can be chosen from the keyer area of the main screen. Ports in use by the rig are marked, and the app shows whether the chosen port works. The keying method, port and buffer (BLE Delay) are saved for each profile
- Added "Connecting a key for CW" to the in-app manual (choosing a method, steps for each device, evening out delays away from home, troubleshooting). PDF versions are on GitHub

#### CW auto reply and decode
- During the report exchange, the app now waits for the other station to hand over with BK or K before replying. It replies mid-message less often, and is no longer delayed by run-together words ("5NNBK") or noise after BK
- HUNT: a target call that is read in pieces (such as JK1AZ and T/1) is now joined and recognised. The app also calls after a closing "TU E E", but not when the station is closing down (CL)
- FT8 (direct CI-V): if the other station's answer is decoded after transmission has started, the app switches to the next message within the same period (up to 2.5 s for FT8, 1 s for FT4; already available via the Pi). Transmissions no longer run into the next receive period, which could miss the reply
- Tuner: a message is shown when you operate it and the rig has no tuner function or the tuner is not connected
- FT8 (direct CI-V, iOS): fixed replies with the two callsigns swapped, R reports not being recognised, and 73 not being sent after RR73
- Added a "Noise level" for CW decode (off by default). Set it from NL in the decode area; weaker audio is not decoded, so fewer meaningless characters appear when there is no signal. Saved for each profile

#### MOD Input (Icom rigs)
- The MOD Input of Icom rigs can be switched automatically (a switch on the settings screen, off by default), so you no longer need to change it in the rig's menu
- Via the Pi: voice = MIC+USB and data = USB while connected. If there is no contact for 30 seconds, the Pi restores the MOD Input to what it was before connecting
- Direct CI-V over Wi-Fi / LAN: voice is set to Wi-Fi only while the app sends voice or F2A. If it cannot be switched, the app does not transmit, to avoid an unmodulated signal
- Supported: IC-705 / IC-905 / IC-9700 / IC-7610 / IC-7300MK2 / IC-7110 (IC-7300 via the Pi only). Nothing is changed over Bluetooth CI-V or on other brands
- Added an "End" button. It restores the MOD Input to what it was before connecting, then disconnects, and shows whether that worked (only when automatic switching is on)

#### Main/Sub rigs (FTX-1, IC-7110, IC-9700, IC-7610)
- Added a "DW ON/OFF" button below the frequency. It turns dual receive (Dualwatch) on or off on the rig; when off, SUB is neither heard nor shown
- On the FTX-1 and similar rigs the VFO button now switches between Main and Sub (it used to cycle Main, M/S, S/M)
- IC-9700 / IC-7610: fixed the frequency not being shown via the Pi, and added Main/Sub switching (not yet confirmed on real rigs)

#### Pi and M5
- Pi API updated to 5.02 (run Admin -> Update Pi after updating the app). Update Hamlib is not needed (unless you use the IC-7110 and did not run it for v5.00). mfsk-core stays at 0.18.0 and the M5 firmware at 4.21
- Update Pi now also updates the program that relays CW keying (cw_bridge.py)

---

## Tested hardware
Keying straight over the USB port has been confirmed on the FTX-1F (RTS). Other rigs, and keying from the phone to a Wifi_Rig_CW Server over direct CI-V, have not been confirmed on real hardware yet. For a proven setup with direct CI-V, link two Wifi_Rig_CW units by Wi-Fi (method F in the manual). The Wifi_Rig_CW client Ver1.44 (ATOM S3 Lite / Chain DualKey) has been confirmed to key the rig when connected to the phone by USB. Please start with a dummy load.
