# v4.24 ストア掲載用「新機能」/ Store "What's New"

Google Play / App Store の「新機能」欄にそのまま貼れる短文です（日本語・英語。各500文字以内）。
App Store（iOS）用は DeepCW の読みが出始める時間（デコード開始から約 8 秒後）を加えた文です（`AppStore_listing_v4.24.md` にもあります）。

---

## 日本語（Google Play）

v4.24 — DeepCW の確定を早く・mfsk-core 0.18.0

・CW受信デコードのニューラル補完（DeepCW）の確定を約1.5秒早くしました。8秒の範囲を0.5秒ごとに読み直し、DSPの読みより約1〜2秒遅れで確定します
・FT8デコーダ mfsk-core を 0.18.0 に更新（CI-V直結時のアプリ内デコーダとRaspberry Pi側）
・About に Pi で実際にビルドされた mfsk-core の版を表示
・Pi API 4.24：アプリ更新後に Admin → Update Pi を実行してください（FT8デコーダの再ビルドに15〜30分）

## 日本語（App Store）

・CW受信デコードのニューラル補完（DeepCW）の確定を約1.5秒早くしました。8秒の範囲を0.5秒ごとに読み直し、DSPの読みより約1〜2秒遅れで確定します（iOS はデコード開始から約8秒後から。これまでは約12秒後）
・FT8デコーダ mfsk-core を 0.18.0 に更新（CI-V直結時のアプリ内デコーダとRaspberry Pi側）
・About に Pi で実際にビルドされた mfsk-core の版を表示
・Pi API 4.24：アプリ更新後に Admin → Update Pi を実行してください（FT8デコーダの再ビルドに15〜30分）

---

## English (Google Play)

v4.24 — Faster DeepCW commits, mfsk-core 0.18.0

- CW decode: DeepCW's copy now settles about 1.5 s sooner. It re-reads an 8-second window every 0.5 s and settles about 1–2 s behind the DSP copy.
- FT8 decoder mfsk-core updated to 0.18.0 (the in-app decoder for CI-V direct mode and the Raspberry Pi).
- About shows the mfsk-core version actually built on the Pi.
- Pi API 4.24: after updating the app, run Admin → Update Pi (rebuilding the FT8 decoder takes 15–30 minutes).

## English (App Store)

- CW decode: DeepCW's copy now settles about 1.5 s sooner. It re-reads an 8-second window every 0.5 s and settles about 1–2 s behind the DSP copy (on iOS, from about 8 s after decoding starts; was about 12 s).
- FT8 decoder mfsk-core updated to 0.18.0 (the in-app decoder for CI-V direct mode and the Raspberry Pi).
- About shows the mfsk-core version actually built on the Pi.
- Pi API 4.24: after updating the app, run Admin → Update Pi (rebuilding the FT8 decoder takes 15–30 minutes).
