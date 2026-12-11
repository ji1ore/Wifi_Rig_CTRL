# Wifi_RIG_CTRL v4.23 リリースノート / Release Notes

**バージョン / Version**: 4.23（Android versionCode 177 / iOS 4.23 (93) / M5 4.21（変更なし / unchanged） / Pi API 4.22（変更なし / unchanged））
**リリース日 / Release date**: 2026-12-11

---

## 日本語

### CW 受信デコード：ニューラル補完（DeepCW）
- ニューラルデコーダ **DeepCW**（MIT ライセンスの公開モデル）を組み込みました。CW デコードの表示は 2 段です。
  - **上の段**：DSP の読みを下線付きですぐに表示し、DeepCW が同じ音声を 12 秒の範囲で読み直した結果で置き換えます（DSP より数秒遅れて確定）。
  - **下の段（緑）**：DSP の読みと dit/dah 符号（従来どおり）。
- 文字の色：灰色＝自信が低い読み（DSP・DeepCW とも）、水色＝スポットやログのコールサイン・公園番号で音声でも確認できたもの、琥珀色＝スポット・ログの候補に読み替えた語。
- DeepCW は単語の区切りを QSO でよく使う語（CQ・DE・POTA・TU・73 など）・コールサイン・番号に合わせて切り直します。
- 処理はすべてスマホの中で行い、音声を外部に送ることはありません。
- iOS は Core ML で動かすため、デコード開始から約 12 秒後に DeepCW の読みが出始めます（Android は約 1 秒後）。

### CW 受信デコード：DSP の改善
- 文字の先頭の短点を雑音として捨ててしまい、J を O、1 を MM、R を N と読む誤りを減らしました。
- 無信号のあとで先頭の長点・短点が引き伸ばされたときの読み違い（J を B や MM と読むなど）を減らしました。
- 弱い信号の単語を辞書の語に置き換える処理（オレンジ表示）は、誤った置き換えが多かったため止めました。

### メイン画面：選択中の相手の表示
- スポットなどで選んだ相手局の **コールサイン・POTA/SOTA 番号・公園/山岳名** を主周波数の下に表示します。
- 横のクリアボタンで、メイン画面・CW TX・RTTY の相手と、交信記録のプリフィルをまとめて消せます。

### Smart HAMLOG 連携
- 送信できたかの判定を、状態コード 2xx かつ応答の `status` が `created` のときだけにしました（届いているのに送り直す誤りを修正）。
- ADIF に `STATION_CALLSIGN`（運用時のコール、/1 などの移動表記を含む）を追加しました。
- 接続テストで、キーの誤り・アドレスの誤り・回数の上限・通信できない を分けて表示します（確かめるのはキーだけで、交信は送りません）。
- まとめて送るときは 1 件ごとに 0.6 秒あけ、429（回数の上限）のときは `Retry-After` の秒数（ないときは 60 秒）待って送り直します。
- 表記を「Smart HAMLOG」「Cloudlog 互換の受け口」にそろえ、ヘルプに預かり期間（7 日・500 件）を追記しました。

### 他のアプリとの連携（URL スキーム）
- `wifirigctrl://setfreq?freq_hz=&mode=&callsign=&pota_ref=&sota_ref=` を公開仕様にしました（GitHub の `URL_SCHEME.md`）。
- **Android も v4.23 から対応**しました（ブラウザからも呼べます）。動きは iOS と同じです：コール・POTA・SOTA は周波数がなくても入る／モードが空なら USB・LSB／リグ未接続なら接続時に合わせる／FT8・FT4 は FT8 画面を開く。
- SP2ALERT 向けの従来の連携（Android のブロードキャスト）も残し、同じ動きにそろえました。

### その他（Android）
- MEMSET でモードを変えたあとや、周波数入力の画面から戻ったあとに、メイン画面上段のモードボタンが細くなり文字が縦に並ぶことがある問題を修正しました（画面を回転させるまで直らなかった）。

### M5 ファームウェア / Pi
- M5（Core2 / Core2Tough / CoreS3SE / M5StopWatch）は v4.21 のまま変更ありません。
- Pi API は 4.22 のまま変更ありません。**Pi の更新（Update Pi）は不要**です。

---

## English

### CW decode: neural assist (DeepCW)
- Added the neural decoder **DeepCW** (an open model under the MIT License). CW decode now shows two lines:
  - **Upper line**: the DSP copy appears immediately, underlined, and is replaced by DeepCW's re-read of the same audio over a 12-second window (it settles a few seconds behind the DSP).
  - **Lower line (green)**: the DSP copy with its dit/dah code (as before).
- Colors: gray = low-confidence copy (DSP or DeepCW), cyan = a callsign or park reference from the spots or your log that was also confirmed in the audio, amber = a word mapped to a spot/log candidate.
- DeepCW re-cuts word boundaries into common QSO words (CQ, DE, POTA, TU, 73, ...), callsigns and numbers.
- Everything runs on the phone; no audio is sent anywhere.
- On iOS (Core ML) DeepCW's copy starts about 12 seconds after decoding starts (about 1 second on Android).

### CW decode: DSP improvements
- Fewer cases where a leading dit was dropped as noise (J read as O, 1 as MM, R as N).
- Fewer misreads when the first element is stretched after silence (J read as B or MM, etc.).
- Turned off the weak-signal dictionary substitution (orange words), which made too many wrong replacements.

### Main screen: selected station
- The **callsign, POTA/SOTA reference and park/summit name** of the station you picked (e.g. from a spot) are shown under the main frequency.
- The clear button next to it clears the station on the main, CW TX and RTTY screens and the log prefill.

### Smart HAMLOG integration
- A QSO now counts as sent only when the status code is 2xx and the response `status` is `created` (fixes resends of QSOs that had arrived).
- Added `STATION_CALLSIGN` (the call used on air, including /1 etc.) to the ADIF.
- The connection test now tells apart a wrong key, a wrong address, the rate limit and no connection (it only checks the key; no QSO is sent).
- Batch sends wait 0.6 s between QSOs; on 429 (rate limit) the app waits for `Retry-After` (60 s if absent) and resends.
- Unified the wording to "Smart HAMLOG" and "Cloudlog-compatible endpoint", and added the 7-day / 500-QSO holding limit to the help.

### Links from other apps (URL scheme)
- `wifirigctrl://setfreq?freq_hz=&mode=&callsign=&pota_ref=&sota_ref=` is now a public specification (`URL_SCHEME.md` on GitHub).
- **Android supports it from v4.23** (also from a browser), with the same behavior as iOS: callsign / POTA / SOTA are filled in even without a frequency, an empty mode becomes USB / LSB, the frequency is applied once the rig connects, and FT8 / FT4 opens the FT8 screen.
- The existing SP2ALERT link (Android broadcast) is kept and now behaves the same way.

### Other (Android)
- Fixed the main-screen mode buttons sometimes becoming very narrow, with their text stacked vertically, after MEMSET changed the mode or after returning from the frequency-entry screen (it stayed that way until the screen was rotated).

### M5 firmware / Pi
- M5 (Core2 / Core2Tough / CoreS3SE / M5StopWatch) stays at v4.21 (unchanged).
- The Pi API stays at 4.22 (unchanged). **No Pi update (Update Pi) is needed.**
