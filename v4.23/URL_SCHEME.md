# Wifi Rig CTRL URL スキーム仕様 / URL Scheme Specification

外部のアプリや Web ページから Wifi Rig CTRL を開き、リグの周波数・モードを合わせたり、交信記録の欄に相手局の情報を入れたりするための公開仕様です。

This is the public specification for opening Wifi Rig CTRL from other apps or web pages to tune the rig (frequency / mode) and to prefill the QSO log fields.

- 文書の版 / Document version: 1.0
- 最終更新 / Last updated: 2026-12-11

---

## 日本語

### 1. 形式

```
wifirigctrl://setfreq?freq_hz=<Hz>&mode=<モード>&callsign=<コール>&pota_ref=<公園>&sota_ref=<サミット>
```

| 値 | 内容 | 例 |
|---|---|---|
| `freq_hz` | 周波数（Hz、整数） | `7041000` |
| `mode` | モードの文字（POTA・SOTA のスポットの字をそのまま渡せます） | `CW`、`SSB`、`FT8` |
| `callsign` | 相手局のコールサイン | `JA1ABC/1` |
| `pota_ref` | 相手局の POTA 番号（カンマ区切りで複数可） | `JP-0001` |
| `sota_ref` | 相手局の SOTA 番号 | `JA/TK-001` |

- 値はすべて省略できます。
- WWFF の番号を渡す値はありません（この版では対応していません）。
- 値は URL エンコードしてください（例: `/` → `%2F`、空白 → `%20`）。
- 知らない値の名前は無視します。将来、値が増えても、古い版のアプリでそのまま呼べます。

例:

```
wifirigctrl://setfreq?freq_hz=7041000&mode=CW&callsign=JA1ABC&pota_ref=JP-0001
```

### 2. 動き

1. `callsign`・`pota_ref`・`sota_ref` を、交信記録（Log QSO）の欄に入れておきます。周波数がなくても入ります。
2. `freq_hz` が正しい値（0 より大きい）のときだけ、リグを合わせます。
3. リグにつながっていないときは、周波数とモードを覚えておき、つながった時点で合わせます。
4. `mode` が `FT8` または `FT4` のときは、合わせたあと FT8 の画面を開きます。
5. 呼ぶたびに Wifi Rig CTRL が前面に出ます。呼んだ側のアプリに戻るのは利用者の操作です。

### 3. モードの対応

| `mode` の値 | リグのモード | フィルター幅 |
|---|---|---|
| `CW`、`CW-R` | CW | 500 Hz |
| `FM`、`C4FM`、`D-STAR`、`DSTAR`、`DMR` | FM | 15 kHz |
| `AM` | AM | 6 kHz |
| `FT8`、`FT4`、`JS8`、`RTTY`、`PSK31`、`PSKR`、`DIGI`、`MSK144` | 10 MHz 以上は USB、未満は LSB | 3 kHz |
| `USB` / `LSB` | USB / LSB | 3 kHz |
| `SSB` | SSB（リグに SSB がなければ、10 MHz 以上は USB、未満は LSB） | 3 kHz |
| 空・上記以外 | 10 MHz 以上は USB、未満は LSB | 3 kHz |

大文字・小文字は区別しません。

### 4. 対応状況

| OS | 状況 |
|---|---|
| iOS | 対応しています。 |
| Android | v4.23 から対応しています（ブラウザからも呼べます）。動きは iOS と同じです。 |

Android の既存のブロードキャスト `com.ji1ore.ACTION_SET_FREQ_MODE`（SP2ALERT 向け）は、互換のため残します。値の名前は上と同じで、extras で渡します（`freq_hz` は Long）。新しく組み込む場合は、両 OS 共通の URL スキームをお使いください。

### 5. 互換性の約束

- 値の名前と意味は変えません。
- 値を足すときは、この文書に追記し、変更の記録に残します。

### 6. 変更の記録

- 1.0（2026-12-11）: 初版。

---

## English

### 1. Format

```
wifirigctrl://setfreq?freq_hz=<Hz>&mode=<mode>&callsign=<call>&pota_ref=<park>&sota_ref=<summit>
```

| Parameter | Meaning | Example |
|---|---|---|
| `freq_hz` | Frequency in Hz (integer) | `7041000` |
| `mode` | Mode string (POTA / SOTA spot mode strings can be passed as is) | `CW`, `SSB`, `FT8` |
| `callsign` | The other station's callsign | `JA1ABC/1` |
| `pota_ref` | The other station's POTA reference (comma-separated list allowed) | `JP-0001` |
| `sota_ref` | The other station's SOTA summit reference | `JA/TK-001` |

- Every parameter is optional.
- There is no parameter for WWFF references (not supported in this version).
- URL-encode the values (e.g. `/` → `%2F`, space → `%20`).
- Unknown parameters are ignored, so callers keep working with older app versions if parameters are added later.

Example:

```
wifirigctrl://setfreq?freq_hz=7041000&mode=CW&callsign=JA1ABC&pota_ref=JP-0001
```

### 2. Behavior

1. `callsign`, `pota_ref` and `sota_ref` are prefilled into the Log QSO fields, even when no frequency is given.
2. The rig is tuned only when `freq_hz` is a valid value (greater than 0).
3. If the rig is not connected, the frequency and mode are kept and applied once the rig connects.
4. When `mode` is `FT8` or `FT4`, the FT8 screen opens after tuning.
5. Each call brings Wifi Rig CTRL to the foreground. Returning to the calling app is up to the user.

### 3. Mode mapping

| `mode` value | Rig mode | Filter width |
|---|---|---|
| `CW`, `CW-R` | CW | 500 Hz |
| `FM`, `C4FM`, `D-STAR`, `DSTAR`, `DMR` | FM | 15 kHz |
| `AM` | AM | 6 kHz |
| `FT8`, `FT4`, `JS8`, `RTTY`, `PSK31`, `PSKR`, `DIGI`, `MSK144` | USB at or above 10 MHz, LSB below | 3 kHz |
| `USB` / `LSB` | USB / LSB | 3 kHz |
| `SSB` | SSB (if the rig has no SSB mode: USB at or above 10 MHz, LSB below) | 3 kHz |
| Empty or anything else | USB at or above 10 MHz, LSB below | 3 kHz |

Values are case-insensitive.

### 4. Platform support

| OS | Status |
|---|---|
| iOS | Supported. |
| Android | Supported from v4.23 (also callable from a browser), with the same behavior as iOS. |

The existing Android broadcast `com.ji1ore.ACTION_SET_FREQ_MODE` (used by SP2ALERT) is kept for compatibility. It uses the same parameter names as extras (`freq_hz` is a Long). New integrations should use the URL scheme, which works the same on both platforms.

### 5. Compatibility promise

- Parameter names and meanings will not change.
- New parameters will be added to this document and noted in the change log.

### 6. Change log

- 1.0 (2026-12-11): First version.
