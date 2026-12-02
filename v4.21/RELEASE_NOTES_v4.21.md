# Wifi_RIG_CTRL v4.21 リリースノート / Release Notes

**バージョン / Version**: 4.21（Android versionCode 175 / iOS 4.21 (91) / M5 4.21 / Pi API 4.21）
**リリース日 / Release date**: 2026-12-02

---

## 日本語

本バージョンは、**A/B・Main/Sub の周波数表示の改善**、**マクロパッドのショートカット設定**、**Pi からのメッセージの英語化**、**FT8 CQ AUTO の修正**などをまとめたアップデートです。

### 周波数表示（Android / iOS / M5）
- 大きい周波数の**左上に、いま選んでいる VFO（A / B / Main / Sub）**を表示します。
- 周波数の**右下に、選んでいない側の周波数とモード**を小さく表示します（例:「B 7.04100 CW」）。
  - Pi 経由: FTX-1 などの Main/Sub 機は、2波表示（M/S、S/M）のときだけ表示します（Main 単独表示ではリグにも Sub が出ないため表示しません）。A/B 機は FT-991 と、Hamlib で反対側を読める機種で表示します。FT-991 は接続直後の CAT が不安定なため接続してから約1分後に表示され、反対側のモードは一度 A/B を切り替えてその側を選んだ後から表示されます（それまでは周波数のみ）。
  - CI-V 直結（Android / iOS）: Icom の CI-V コマンドで反対側を読みます。読めない機種では表示しません。
- Android: 「MHz」を周波数の数字のすぐ右に付けました。

### マクロパッド（Android / iOS）
- ショートカットキーを使うかどうか（OFF にするとパッドは通常のキーボードとして動作）と、効かせる画面（メイン画面のみ／すべての画面）を選べます。
- 「すべての画面」にすると、メイン画面以外でもノブで周波数の UP/DOWN、モード・SPK・VFO のキーが使えます（PTT と項目の選択はメイン画面のみ。文字入力中は効きません）。

### 画面・操作（Android / M5）
- ボタンの色の意味を統一しました: 濃い青＝モード、薄い青＝ノブで変える項目、紫＝送信関連（PTT・CW TX・FT8/RTTY・APRS、受信のみの ACARS も含む）、ティール＝画面を開く、濃い緑／黄緑＝OFF／ON、グレー＝使えない。
- Android: ACARS をボタン一覧へ、MEM SET を上段へ移しました。ACARS 画面の飛行機アイコンを小さくし、ACARS 画面も画面オフ（DispOff）設定に従うようにしました。

### Pi からのメッセージの言語
- アプリの表示言語を Pi に伝え、Pi から届くメッセージやログ（セットアップ・更新・エラー）を、アプリと同じ言語（日本語／英語）で表示します。

### FT8
- Pi 経由の CQ AUTO で、/1 などの複合コールの相手のときに Stream が進まない問題を修正しました。
- CQ AUTO で、RR73 の後に 73 を送らずに QSO が終わることがある問題と、直前の相手から遅れて届いた 73 などに反応して Stream が止まる問題を修正しました。
- mfsk-core 0.17.0 に対応しました（Pi 経由・CI-V 直結とも）。CI-V 直結では、従来どおり版を固定した配布ファイルを SHA-256 で照合してから使い、アプリには同梱しません。

### 修正（iOS）
- CI-V 接続の IP アドレス・ユーザー名・パスワード・ポートが保存されず、接続画面を開き直すと元に戻る問題を修正しました。
- 起動画面にアプリのバージョンを表示するようにしました。

### Pi の更新について
- 本バージョンは **Pi API を 4.21 に更新**します。**Pi の更新（Admin → Update Pi）が必要**です（更新しないとアプリに Pi API 不一致の警告が表示され、反対側 VFO の表示と英語メッセージは使えません）。

---

## English

This update improves the **A/B and Main/Sub frequency display**, adds **macro-pad shortcut settings**, shows **messages from the Pi in English**, and fixes **FT8 CQ AUTO**.

### Frequency display (Android / iOS / M5)
- The **selected VFO (A / B / Main / Sub)** is shown at the **top-left of the large frequency**.
- The **other VFO's frequency and mode** are shown small at the **bottom-right** (e.g. "B 7.04100 CW").
  - Via the Pi: on Main/Sub rigs such as the FTX-1 they appear only in dual display (M/S, S/M), because in Main-only display the rig does not show the Sub side either. On A/B rigs they appear on the FT-991 and on rigs whose other VFO Hamlib can read. On the FT-991, whose CAT is unstable right after connecting, they appear about 1 minute after connecting, and the other side's mode appears only after you have switched A/B once and selected that side (until then only the frequency is shown).
  - CI-V direct (Android / iOS): read with Icom CI-V commands. Nothing is shown on rigs that cannot report the other VFO.
- Android: "MHz" now sits right after the frequency digits.

### Macro pad (Android / iOS)
- Choose whether to use shortcut keys (when off, the pad works as a normal keyboard) and where they work (main screen only / all screens).
- With "All screens", the knob changes the frequency UP/DOWN and the mode, SPK and VFO keys work on other screens too (PTT and item selection stay on the main screen; shortcuts are ignored while typing).

### Screens and controls (Android / M5)
- Button colors now have consistent meanings: dark blue = mode, light blue = item the knob adjusts, purple = transmit-related (PTT, CW TX, FT8/RTTY, APRS; also receive-only ACARS), teal = opens a screen, dark green / light green = OFF / ON, gray = not available.
- Android: ACARS moved into the button grid and MEM SET to the top row. The aircraft icon on the ACARS screen is smaller, and the ACARS screen now follows the screen-off (DispOff) setting.

### Language of messages from the Pi
- The app tells the Pi its display language, so messages and logs from the Pi (setup, update, errors) appear in the same language as the app (English or Japanese).

### FT8
- Fixed CQ AUTO via the Pi not advancing when the other station uses a compound call such as /1.
- Fixed CQ AUTO sometimes ending a QSO without sending 73 after RR73, and stalling when a late 73 from the previous station arrived.
- Updated to mfsk-core 0.17.0 (via the Pi and CI-V direct). In CI-V direct mode the fixed, versioned files are still verified by SHA-256 before use and are not bundled in the app.

### Fixes (iOS)
- Fixed the CI-V IP address, user name, password and ports not being saved and reverting when the connect screen was reopened.
- The launch screen now shows the app version.

### Updating the Pi
- This release updates the **Pi API to 4.21**. **Update the Pi (Admin → Update Pi)** — otherwise the app shows a Pi API mismatch warning, and the other-VFO display and English messages are not available.
