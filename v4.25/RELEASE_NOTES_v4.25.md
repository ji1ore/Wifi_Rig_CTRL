# Wifi_RIG_CTRL v4.25 リリースノート / Release Notes

**バージョン / Version**: 4.25（Android versionCode 179 / iOS 4.25 (build 95) / M5 4.21（変更なし） / Pi API 4.25）
**リリース日 / Release date**: 2026-12-21

---

## 日本語

### Android
#### CW 自動応答（新機能）
- CW 送信画面に AUTO RUN／AUTO HUNT／自動停止／文面 を追加。受信デコードの結果を使って簡単な交信に自動で応答します
- RUN：CQ を出し、呼んできた局にレポート（相手のコール UR 599 … BK）を送り、相手の確認（R TU／599）で「TU 自局コール」を送ってログに残します。相手の「TU TU 73 EE」を聞いたらすぐ次の CQ
- HUNT：DX 欄の局（空なら CQ を出している局）が受付状態になったら「自局コール K」で呼び、レポート交換のあと「TU 73」で締めます
- 確信の持てないコールは部分コール＋? や QRZ? で聞き返します。DeepCW の読みも判定に使います
- 聞き返しを経た交信は「要確認」としてログに残し、eQSL／Smart HAMLOG へは自動送信しません
- 運用者が見ている前提の機能です。操作が10分ないと止まり、自動で10交信続くと確認待ちになります。状態欄の長押しで判定記録を表示

#### CW
- DX ボタン：UR 599 の前に相手のコールを入れます（CQ／ANS 共通。自動応答のレポートにも反映）
- デコード欄の水色コールを長押しで DX 欄に入れられます
- CW スキマー：S メーターのタップで、帯域内の複数の CW 局を同時にデコード。行をタップするとその局に周波数を合わせて戻ります
- CW の後段補正が、別の正しいコールを自局コールに書き換えないようにしました

#### スポット
- コメントに QRT（運用終了）とあるスポットに赤い QRT マークを付けて薄く表示（POTA／SOTA 一覧・バンドスコープ・FT8 のスポット情報）

#### FT8
- Pi 経由：自局の送信が周期の境界をまたぐと相手の返信周期を捨てていたため、同じ文を送り続けて次に進まないことがありました。録音を続けて返信を復号し、遅れて始まった送信は周期内に収まるよう頭を詰めます
- CI-V 直結：交信中は速い復号（ft8_lib）で次の送信文を決めます

#### F2A（FM の CW）
- 送信が止まらない（PTT が切れない）ことがあった問題を修正（PTT OFF の順序と送り直し、文字送信の停止時に PTT OFF）

#### Pi・M5
- Pi API を 4.25 に更新（アプリ更新後に Admin → Update Pi が必要）。mfsk-core は 0.18.0 のまま。M5 ファームウェアは 4.21 のまま

### iOS
#### CW 自動応答（新機能）
- CW 送信画面に AUTO RUN／AUTO HUNT／自動停止／文面 を追加。受信デコードの結果を使って簡単な交信に自動で応答します（判定は Android 版と同じ）
- RUN：CQ を出し、呼んできた局にレポート（相手のコール UR 599 … BK）を送り、相手の確認（R TU／599）で「TU 自局コール」を送ってログに残します。相手の「TU TU 73 EE」を聞いたらすぐ次の CQ
- HUNT：DX 欄の局（空なら CQ を出している局）が受付状態になったら「自局コール K」で呼び、レポート交換のあと「TU 73」で締めます
- 確信の持てないコールは部分コール＋? や QRZ? で聞き返します。DeepCW の読みも判定に使います
- 聞き返しを経た交信は「要確認」としてログに残し、eQSL／Smart HAMLOG へは自動送信しません
- 運用者が見ている前提の機能です。操作が10分ないと止まり、自動で10交信続くと確認待ちになります。状態欄の長押しで判定記録を表示

#### CW
- DX ボタン：UR 599 の前に相手のコールを入れます（CQ／ANS 共通。自動応答のレポートにも反映）
- デコード欄の水色コールを長押しで DX 欄に入れられます

#### スポット
- コメントに QRT（運用終了）とあるスポットに赤い QRT マークを付けて薄く表示（POTA／SOTA 一覧・バンドスコープ）

#### FT8
- Pi 経由：自局の送信が周期の境界をまたぐと相手の返信周期を捨てていたため、同じ文を送り続けて次に進まないことがありました。録音を続けて返信を復号し、遅れて始まった送信は周期内に収まるよう頭を詰めます
- CI-V 直結：交信中は速い復号（ft8_lib）で次の送信文を決めます

#### Pi・M5
- Pi API を 4.25 に更新（アプリ更新後に Admin → Update Pi が必要）。mfsk-core は 0.18.0 のまま。M5 ファームウェアは 4.21 のまま

---

## English

### Android
#### CW auto reply (new)
- AUTO RUN / AUTO HUNT / AUTO STOP / TEXT on the CW transmit screen answer simple QSOs automatically from the received decode
- RUN: calls CQ, sends a report ("<call> UR 599 ... BK") to the station that answers, and after their "R TU / 599" sends "TU <my call>" and logs the QSO. A closing "TU TU 73 EE" from the other side starts the next CQ right away
- HUNT: when the station in the DX field (or, if it is empty, the station calling CQ) is ready, calls it with "<my call> K" and closes with "TU 73" after the report exchange
- Uncertain callsigns are asked back with a partial call + "?" or "QRZ?". DeepCW's copy is used in the decision too
- QSOs that needed asking back are logged as "check" and are not sent to eQSL / Smart HAMLOG automatically
- Use it only while you are watching: it stops after 10 minutes without your input and pauses for confirmation after 10 automatic QSOs. Long-press the status line to see its decision log

#### CW
- DX button: puts the other station's callsign before "UR 599" (CQ and ANS; also used by the auto reply)
- Long-press a cyan callsign in the decode to put it in the DX field
- CW skimmer: tap the S-meter to decode several CW signals in the passband at once; tap a line to move the rig onto that signal and return
- The CW post-correction no longer rewrites a different, valid callsign into your own call

#### Spots
- Spots whose comment says QRT (off the air) get a red QRT mark and are dimmed (POTA / SOTA lists, band scope, FT8 spot info)

#### FT8
- Via the Pi: when your transmission ran over the period boundary, the Pi skipped the other station's reply period, so the QSO could repeat the same message. It now keeps recording and decodes the reply, and a late-starting transmission is trimmed at the head so it ends within its period
- CI-V direct: during a QSO the next message is decided from the fast decoder (ft8_lib)

#### F2A (CW on FM)
- Fixed transmission sometimes not ending (PTT staying on): PTT OFF ordering and retry, and PTT OFF when a text send is stopped

#### Pi / M5
- Pi API updated to 4.25 (run Admin -> Update Pi after updating the app). mfsk-core stays at 0.18.0. M5 firmware stays at 4.21

### iOS
#### CW auto reply (new)
- AUTO RUN / AUTO HUNT / AUTO STOP / TEXT on the CW transmit screen answer simple QSOs automatically from the received decode (same logic as the Android version)
- RUN: calls CQ, sends a report ("<call> UR 599 ... BK") to the station that answers, and after their "R TU / 599" sends "TU <my call>" and logs the QSO. A closing "TU TU 73 EE" from the other side starts the next CQ right away
- HUNT: when the station in the DX field (or, if it is empty, the station calling CQ) is ready, calls it with "<my call> K" and closes with "TU 73" after the report exchange
- Uncertain callsigns are asked back with a partial call + "?" or "QRZ?". DeepCW's copy is used in the decision too
- QSOs that needed asking back are logged as "check" and are not sent to eQSL / Smart HAMLOG automatically
- Use it only while you are watching: it stops after 10 minutes without your input and pauses for confirmation after 10 automatic QSOs. Long-press the status line to see its decision log

#### CW
- DX button: puts the other station's callsign before "UR 599" (CQ and ANS; also used by the auto reply)
- Long-press a cyan callsign in the decode to put it in the DX field

#### Spots
- Spots whose comment says QRT (off the air) get a red QRT mark and are dimmed (POTA / SOTA lists, band scope)

#### FT8
- Via the Pi: when your transmission ran over the period boundary, the Pi skipped the other station's reply period, so the QSO could repeat the same message. It now keeps recording and decodes the reply, and a late-starting transmission is trimmed at the head so it ends within its period
- CI-V direct: during a QSO the next message is decided from the fast decoder (ft8_lib)

#### Pi / M5
- Pi API updated to 4.25 (run Admin -> Update Pi after updating the app). mfsk-core stays at 0.18.0. M5 firmware stays at 4.21
