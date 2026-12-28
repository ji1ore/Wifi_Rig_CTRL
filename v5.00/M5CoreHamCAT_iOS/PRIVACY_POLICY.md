# WifiRigCTRL — Privacy Policy / プライバシーポリシー

**WifiRigCTRL (Android / iOS)**
Last updated: 2026-12-29（v5.00）

---

## 日本語

### 基本方針

WifiRigCTRL は、開発者が運営するサーバーを持たず、開発者が利用者の情報を受け取ることはありません。広告・アナリティクス・使用状況の追跡も行いません。
設定値やログは原則として端末内に保存されます。ただし、以下「外部サービスとの通信」に記載する機能を利用した場合に限り、各サービスと通信します。

### 端末内で扱う情報

| 情報 | 用途 | 保存先 |
|---|---|---|
| 接続先ホスト名・ポート・APIキー | ユーザーが設定した Raspberry Pi / 無線機への接続情報 | 端末内 |
| コールサイン・APRS SSID・座標 | APRS ビーコン送信・ログ記録の設定 | 端末内 |
| 交信ログ（QSO） | ログ記録・ADIF / CSV 出力 | 端末内 |
| GPS 位置情報（任意） | APRS ビーコン／FT8 グリッドロケーター／受信局方位の表示（明示的に許可した場合のみ） | 保存しない |
| マイク音声 | PTT 送信中にのみ無線機へストリーミング（録音・保存なし） | 保存しない |
| 受信音声（FT8） | 端末内でのFT8デコード（後述） | 保存しない |
| ローカルネットワーク通信 | 同一LAN／VPN内の Raspberry Pi・無線機・M5デバイスとの制御通信 | — |
| Bluetooth / USB | 無線機（CI-V）・CWキーヤー・マクロパッド等との接続 | — |

> **APRS送信に関する注記**: APRSビーコンを送信すると、設定した位置情報とコールサインがアマチュア無線の電波として公開送信されます。これはユーザーの操作により行われ、開発者のサーバーへは送信されません。

### 外部サービスとの通信

以下の機能を使用したときに、アプリは各サービスへ直接通信します。通信の際、通常のインターネット通信と同様に、各サービスには端末のIPアドレス等が伝わります。各サービスでの情報の取り扱いは、それぞれのプライバシーポリシーに従います。

| サービス | 機能 | 送信される情報 |
|---|---|---|
| jl1nie.github.io（GitHub Pages） | CI-V直結時の FT8 デコーダ（mfsk-core）の読み込み | 読み込み要求のみ。受信音声・コールサイン等は送信しません（デコードは端末内で実行） |
| POTA（api.pota.app） | スポット取得、ハント実績の取得 | スポット取得は要求のみ。実績取得時はユーザーがログインしたアカウントの認証情報 |
| SOTA（sota.org.uk / sotadata.org.uk） | スポット・山岳リストの取得、チェイスログの送信 | ログ送信時はユーザーのアカウント情報と交信ログ |
| eQSL（eqsl.cc） | 交信ログのアップロード（設定した場合） | ユーザーのアカウント情報と交信ログ |
| Smart HAMLOG / Cloudlog 互換サーバー | 交信ログの送信（設定した場合） | ユーザーが設定したサーバーURL・APIキーと交信ログ |
| Dropbox（Android） | 設定・ログのバックアップ／復元（設定した場合） | ユーザーのDropboxアカウントでの認証情報とバックアップデータ |
| RepeaterBook（Android） | レピータ情報の取得（APIトークンを設定した場合） | 取得要求とユーザーが設定したトークン |
| PSK Reporter（report.pskreporter.info） | FT8 受信レポートの送信（Raspberry Pi 経由・「Send to PSKReporter」をオンにした場合のみ） | 自局コールサイン・グリッドロケーター・受信した局のコールサイン／周波数／SNR（ユーザーの Raspberry Pi から送信） |
| アイコム（www.icom.co.jp） | D-STAR レピーター一覧の取得（「最新の一覧を取得」を押し、ページでダウンロードした場合のみ） | ページの閲覧とダウンロードの要求のみ |

PSK Reporter の地図表示・DuckDNS などへのリンクは、端末のブラウザで開きます。

### 第三者への情報提供

開発者は利用者の情報を収集しておらず、第三者に提供することもありません。上記の外部サービスへの通信は、ユーザーがその機能を使用した場合にのみ行われます。

### 広告・アナリティクス

本アプリは広告および使用状況の追跡機能を含みません。

### 変更について

プライバシーポリシーを変更する場合は、このページを更新します。

### お問い合わせ

jiro.ueno0213@gmail.com

---

## English

### Overview

WifiRigCTRL has no developer-operated server, and the developer does not receive any of your information. The app contains no advertising, analytics or usage tracking.
Settings and logs are stored on your device. The app communicates with external services only when you use the features listed under "Communication with External Services" below.

### Information Handled on Your Device

| Information | Purpose | Storage |
|---|---|---|
| Host, port, API key | Connection settings for your Raspberry Pi / radio | On device |
| Callsign, APRS SSID, coordinates | APRS beacon and logging settings | On device |
| QSO log | Logging and ADIF / CSV export | On device |
| GPS location (optional) | APRS beacon / FT8 grid locator / bearing to received stations, only when explicitly permitted | Not stored |
| Microphone audio | Streamed to the radio only while PTT is active (not recorded) | Not stored |
| Received audio (FT8) | FT8 decoding on the device (see below) | Not stored |
| Local network access | Control communication with your Raspberry Pi / radio / M5 devices on your LAN or VPN | — |
| Bluetooth / USB | Connection to the radio (CI-V), CW keyers, macro pads, etc. | — |

> **Note on APRS transmission**: When you transmit an APRS beacon, your configured position and callsign are broadcast publicly over amateur radio. This occurs by your own action and is not sent to the developer.

### Communication with External Services

When you use the features below, the app connects directly to the corresponding service. As with any internet connection, the service receives your device's IP address and similar connection information. Each service handles data under its own privacy policy.

| Service | Feature | Data sent |
|---|---|---|
| jl1nie.github.io (GitHub Pages) | Loading the FT8 decoder (mfsk-core) for CI-V direct mode | Download request only. No audio or callsign is sent; decoding runs on the device |
| POTA (api.pota.app) | Spots and hunter statistics | Request only for spots; your login credentials when fetching your statistics |
| SOTA (sota.org.uk / sotadata.org.uk) | Spots, summit list, chaser log upload | Your account credentials and QSO log when uploading |
| eQSL (eqsl.cc) | QSO log upload (if configured) | Your account credentials and QSO log |
| Smart HAMLOG / Cloudlog-compatible server | QSO log upload (if configured) | Server URL and API key you set, and QSO log |
| Dropbox (Android) | Backup / restore of settings and logs (if configured) | Your Dropbox authorization and backup data |
| RepeaterBook (Android) | Repeater list (if an API token is set) | Request and the token you set |
| PSK Reporter (report.pskreporter.info) | FT8 reception reports (via your Raspberry Pi, only when "Send to PSKReporter" is on) | Your callsign and grid locator, and the callsign / frequency / SNR of stations you received (sent from your Raspberry Pi) |
| Icom Japan (www.icom.co.jp) | D-STAR repeater list (only when you tap "Get the latest list" and download it on that page) | Requests for the page and the file only |

Links to the PSK Reporter map, DuckDNS, etc. open in your device's browser.

### Third-Party Sharing

The developer does not collect your information and does not share it with third parties. Communication with the external services above occurs only when you use those features.

### Advertising & Analytics

This app contains no advertisements and no usage tracking.

### Changes

We will update this page if the privacy policy changes.

### Contact

jiro.ueno0213@gmail.com
