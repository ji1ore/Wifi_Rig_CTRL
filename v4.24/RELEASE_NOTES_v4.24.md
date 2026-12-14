# Wifi_RIG_CTRL v4.24 リリースノート / Release Notes

**バージョン / Version**: 4.24（Android versionCode 178 / iOS 4.24 (94) / M5 4.21（変更なし / unchanged） / Pi API 4.24）
**リリース日 / Release date**: 2026-12-14

---

## 日本語

### CW 受信デコード：DeepCW の確定を早く
- ニューラル補完 **DeepCW** が読み直す範囲を 12 秒から 8 秒に縮め、0.5 秒ごとに読み直すようにしました（これまでは 1 秒ごと）。DSP の読みより約 1〜2 秒遅れで確定します（これまでより約 1.5 秒早い）。
- 録音と合成信号の 7 種類で評価し、正しく読めた割合は平均 77.2% → 78.2% でした（以前と同じかそれ以上）。
- iOS は Core ML のモデルを 8 秒入力に作り直しました。DeepCW の読みはデコード開始から約 8 秒後に出始めます（これまでは約 12 秒後。Android は約 1 秒後で変更なし）。

### FT8：mfsk-core 0.18.0
- CI-V 直結時にアプリが使う FT8 デコーダ **mfsk-core**（JL1NIE局、Web 部品）を 0.18.0 のスナップショットに更新しました。読み込む前の SHA-256 照合も新しい値にしています。
- Raspberry Pi 側の mfsk-core も 0.18.0 に更新しました。
- About の Pi 情報に、Pi で実際にビルドできた mfsk-core の版を表示するようにしました（まだビルドしていないときは「not built」）。

### Pi / M5
- **Pi API を 4.24 に更新しました。アプリを更新したら Admin → Update Pi を実行してください。** FT8 デコーダ（mfsk-decode）の再ビルドに 15〜30 分かかります。
- M5（Core2 / Core2Tough / CoreS3SE / M5StopWatch）は v4.21 のまま変更ありません。

---

## English

### CW decode: faster DeepCW commits
- The neural assist **DeepCW** now re-reads the audio over an 8-second window (was 12 s) every 0.5 s (was every 1 s). Its copy settles about 1–2 s behind the DSP copy — about 1.5 s sooner than before.
- On 7 test streams (recordings and synthetic signals) the average copy accuracy went from 77.2% to 78.2% (the same or better).
- On iOS the Core ML model was rebuilt for 8-second input. DeepCW's copy starts about 8 s after decoding starts (was about 12 s; Android is unchanged at about 1 s).

### FT8: mfsk-core 0.18.0
- The FT8 decoder **mfsk-core** (by JL1NIE, a web component) that the app uses in CI-V direct mode moves to the 0.18.0 snapshot. The SHA-256 check before loading uses the new values.
- mfsk-core on the Raspberry Pi is updated to 0.18.0 too.
- The Pi information in About now shows the mfsk-core version actually built on the Pi ("not built" if it has not been built yet).

### Pi / M5
- **The Pi API is updated to 4.24. After updating the app, run Admin → Update Pi.** Rebuilding the FT8 decoder (mfsk-decode) takes 15–30 minutes.
- M5 firmware (Core2 / Core2Tough / CoreS3SE / M5StopWatch) stays at v4.21.
