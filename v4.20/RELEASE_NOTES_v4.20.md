# Wifi_RIG_CTRL v4.20 リリースノート / Release Notes

**バージョン / Version**: 4.20（Android versionCode 173 / iOS 4.20 (90) / M5 4.20 / Pi API 4.20）
**リリース日 / Release date**: 2026-12-01

---

## 日本語

本バージョンは、**マクロパッド（外部キーパッド）対応**、**CI-V 直結でのスマホ単体 APRS**、**Pi 上の自作 APRS 受信デコーダ**、**ACARS 受信**、**FTX-1 など Main/Sub 機の操作改善**、M5 の **MEM（POTA/SOTA スポット）画面** をまとめた大型アップデートです。

### マクロパッド / 外部キーボード（Android / iOS）
- USB/Bluetooth のマクロパッドやロータリーエンコーダーで、メイン操作画面を操作できます。
- ノブの左右回しは「選択中の項目の UP/DOWN」（向きの入れ替え可）。その他のキーは、項目選択（FREQ/STEP など）・モード（FM/CW など）・SPK・PTT・VFO に自由に割り当てられます。
- 「Macro Pad Keys」画面で押したキーがその場で分かります（Input Test 付き）。MEM 一覧もノブで上下に選べます。
- 初期割り当て: キー1=CW / 2=FM / 3=STEP / 4=SPK / 5=PTT / 6=FREQ、ノブ=UP/DOWN、ノブ押し=次の項目。
- Android：CH57x 系の小型マクロパッド（USB 1189:8890）へ、アプリから上記の割り当てを書き込めます（スマホに USB で接続）。
- **ショートカットは USB のみ**：Bluetooth キーボードのキーは通常の文字入力として扱い、ショートカットは動きません（Android）。
- **キーボード接続中も画面キーボードで入力**：Android はアプリ表示中に USB パッドを直接読むため、iOS はアプリ独自の画面キーボードで、文字入力欄に画面キーボードを表示します。
- Android：パッドへの書き込みで「ノブ押し込み＝⏏」も選べます（iPhone/iPad では画面キーボードの表示切替用）。

### APRS
- **CI-V 直結（Pi なし）でも APRS を送受信**できます。スマホで 1200bps の変調・復調を行います（Wi-Fi CI-V は RS-BA1 音声、Android の Bluetooth CI-V は RS-BA1 ハイブリッド接続またはケーブル接続）。
- **Pi 上の自作 APRS 受信デコーダ**（DireWolf 不要・1200/9600bps）を追加。受信方式を「自作 / DireWolf / OFF」から選べます（Android / iOS / M5）。
- 受信デコードは **ステレオ（Main/Sub 両方）** で行うため、FTX-1 などで M/S 表示・Sub が別周波数のときも Main 側のビーコンを受信できます。
- 受信ビーコンの方位・距離は、スマホの現在地（なければ手動設定位置）を基準に表示します。
- CI-V APRS の送信が時々出ない問題、Bluetooth CI-V で変調が乗らない問題を修正。

### ACARS 受信（Pi 経由）
- 131.450MHz の VHF ACARS を Pi 上で受信・デコードし、機体・メッセージを表示します（受信内容は表示と Pi 内保存のみ）。

### Main/Sub 機（FTX-1 など）
- アプリ・M5 の表示（Main / M/S / S/M）と、リグ本体の操作側がずれる問題を修正。接続時にリグを M5 の表示に合わせます。
- MEM（POTA スポット）から選んだ周波数が、表示中の側（Main）に設定されるよう修正。
- APRS 開始時、APRS で使う側を FM 系モードに切り替えます（モードが違うとビーコンが出ないため）。

### M5（Core2 / Core2Tough / CoreS3SE / M5StopWatch）
- **MEM 画面（POTA/SOTA スポット）**：タップしたスポットの周波数・モードへ移動。絞り込みボタンの長押しで、プログラム（国・地域）一覧から選択。ノブ（StopWatch は青/黄ボタン）で一覧を上下。
- MEM ボタンをリグ名が隠れない位置へ移動。
- SPK 長押しの音量モードから、リグ本体の音量（AF）も調整できます。
- APRS 設定で、Pi の受信用取り込みデバイス（CODEC など）を選べます（リグ内蔵モデム使用時も）。

### 安定性・その他
- iOS：Pi 経由で FTX-1 に接続した直後に「リグ切断」が出る問題を修正。
- Pi：接続要求が重なると rigctld が2つ起動し CAT が応答しなくなる問題を修正。CW キーヤー中継がリグの CAT ポートを占有しないようにしました。
- Android：CI-V を一度切断した後に再接続できない問題を修正。
- CI-V 直結の FT8 は、JL1NIE 局の mfsk-core を実行時に読み込む方式です（アプリには同梱しません）。読み込む前に配布ファイルを SHA-256 で照合し、一致した場合のみ使用します。端末にはキャッシュしません。圏外などで読み込めない場合は、同梱の ft8_lib でデコードを続けます。
- プライバシーポリシーを更新しました（外部サービスとの通信内容を明記）。

### Pi の更新について
- 本バージョンは **Pi API を 4.20 に更新**します。**Pi の更新（Admin → Update Pi）が必要**です（更新しないとアプリに Pi API 不一致の警告が表示されます）。

---

## English

This is a major update: **macro-pad (external keypad) support**, **phone-only APRS over CI-V**, an **APRS receive decoder on the Pi**, **ACARS reception**, **better handling of Main/Sub rigs such as the FTX-1**, and a **MEM (POTA/SOTA spots) screen on the M5**.

### Macro pad / external keyboard (Android / iOS)
- Operate the main control screen with a USB/Bluetooth macro pad or rotary encoder.
- Knob left/right = UP/DOWN of the selected item (direction can be reversed). Other keys can be assigned to an item (FREQ/STEP …), a mode (FM/CW …), SPK, PTT or VFO.
- The "Macro Pad Keys" screen shows which key you pressed (with an Input Test). The MEM list can also be scrolled with the knob.
- Default layout: Key1=CW / 2=FM / 3=STEP / 4=SPK / 5=PTT / 6=FREQ, knob=UP/DOWN, knob press=next item.
- Android: writes this layout to CH57x-type mini macro pads (USB 1189:8890) directly from the app (pad connected to the phone by USB).
- **Shortcuts are USB-only**: keys from a Bluetooth keyboard are treated as normal text input and never trigger shortcuts (Android).
- **On-screen keyboard stays available with a pad connected**: Android reads the USB pad itself while the app is in the foreground; iOS shows the app's own on-screen keyboard in text fields.
- Android: when programming the pad you can also choose "knob press = ⏏" (toggles the on-screen keyboard on iPhone/iPad).

### APRS
- **APRS send/receive over CI-V without a Pi.** The phone does the 1200 bps modulation/demodulation (Wi-Fi CI-V uses RS-BA1 audio; Android Bluetooth CI-V uses the RS-BA1 hybrid link or a cable).
- **New APRS receive decoder on the Pi** (no DireWolf needed, 1200/9600 bps). Choose the RX decoder: Own / DireWolf / OFF (Android / iOS / M5).
- RX decoding is **stereo (both Main and Sub)**, so beacons on Main are decoded even when an FTX-1 is in M/S dual display with Sub on another frequency.
- Bearing/distance to received stations uses the phone's current location (or the manual position).
- Fixed CI-V APRS transmissions sometimes not keying, and no modulation over Bluetooth CI-V.

### ACARS reception (via Pi)
- Receives and decodes VHF ACARS on 131.450 MHz on the Pi and shows aircraft and messages (display and on-Pi storage only).

### Main/Sub rigs (FTX-1 etc.)
- Fixed the app/M5 display (Main / M/S / S/M) getting out of sync with the side the rig is operating. On connect the rig is set to match the M5 display.
- Frequencies picked from MEM (POTA spots) now go to the displayed side (Main).
- Starting APRS switches the APRS side to an FM-type mode (beacons are not sent otherwise).

### M5 (Core2 / Core2Tough / CoreS3SE / M5StopWatch)
- **MEM screen (POTA/SOTA spots)**: tap a spot to tune to its frequency and mode; long-press the filter button to choose a program (country/region); move through the list with the knob (blue/yellow buttons on the StopWatch).
- Moved the MEM button so it no longer hides the rig name.
- From the SPK long-press volume mode you can also adjust the rig's own volume (AF).
- APRS settings: choose the Pi capture device (CODEC etc.) used for reception, also when using the rig's built-in modem.

### Stability & other
- iOS: fixed "rig disconnected" right after connecting to an FTX-1 via the Pi.
- Pi: fixed two rigctld instances starting when connect requests overlap (CAT stopped answering). The CW keyer bridge no longer takes over the rig's CAT port.
- Android: fixed not being able to reconnect after disconnecting CI-V.
- FT8 over CI-V loads JL1NIE's mfsk-core at run time (it is not bundled in the app). The downloaded files are checked against SHA-256 values built into the app before use and are not cached on the device. When it cannot be loaded (e.g. offline), decoding continues with the bundled ft8_lib.
- Updated the privacy policy (now lists communication with external services).

### Pi update
- This release **updates the Pi API to 4.20**. A **Pi update (Admin → Update Pi) is required** (otherwise the app shows a Pi API version-mismatch warning).
