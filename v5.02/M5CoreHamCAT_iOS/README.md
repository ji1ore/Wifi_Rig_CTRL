# WifiRigCTRL (iOS) — v5.02

iPhone / iPad からアマチュア無線機をWi-Fi経由でリモート操作するコントローラーアプリ。

> **English summary** — WifiRigCTRL is an iOS controller app for amateur (ham) radio operators. It connects to a transceiver over Wi-Fi via a Raspberry Pi (Hamlib/FastAPI) or directly to an IC-705 / IC-9700 (CI-V). Features: RX audio, PTT/mic TX, CW decode & send, BLE CW keyer, USB-NCM CW relay, FT8/FT4 local decode (CI-V mode), RTTY AFSK TX/RX, APRS beacon, QSO log, Raspberry Pi SSH one-tap setup, POTA/SOTA spot recall, multiple profiles.

---

## 動作要件

本アプリ単体では動作しません。次のいずれかのハードウェアが必要です。

| 接続方式 | 必要なもの |
|---|---|
| **Raspberry Pi 経由** | Raspberry Pi Zero 2W 以上のスペック（Hamlib + FastAPI サーバー導入済み）＋ 対応無線機<br>※ FT8デコードには Raspberry Pi 4 以上推奨 |
| **CI-V 直接接続（Wi-Fi）** | Icom IC-705 または IC-9700（iPhone と同一Wi-Fiネットワーク） |
| **CI-V 直接接続（Bluetooth）** | Icom IC-705（Bluetooth接続対応）|

- iOS 17.0 以上
- iPhone / iPad（Wi-Fi接続必須）
- Raspberry Pi セットアップ手順・サーバーファームウェア: https://github.com/ji1ore/Wifi_Rig_CTRL

---

## 接続方式別 星取表

| 機能 | Raspberry Pi 経由 | CI-V 直接接続 |
|---|:---:|:---:|
| 周波数表示・変更 | ○ | ○ |
| モード表示・変更 | ○ | ○ |
| フィルタ幅変更 | ○ | ○ |
| Sメーター表示 | ○ | ○ |
| 送信出力（RF Power）変更 | ○ | ○ |
| スケルチ変更 | ○ | ○ |
| ブレークイン（BK-IN）ON/OFF | ○ | ○ |
| PTT ON/OFF | ○ | ○ |
| マイク音声 TX（PTT中ストリーミング） | ○ | ○ |
| 受信音声 RX（スピーカー再生） | ○ | ○ |
| CW テキスト送信 | ○ | △ ※1 |
| CW デコード（受信音声） | ○ | ○ |
| BLE CWキーヤー（DualKey-BLE 等） | ○ | △ ※2 |
| USB CWキーヤー（F2A Keyer Link／Wifi_Rig_CW Ver1.44） | ○ | △ ※2 |
| USB-NCM CWキーヤー（AtomS3 Lite Ver1.43） | ○ | × |
| CQ リピート | ○ | △ ※2 |
| ノイズリダクション（NR） | ○ | × |
| Wi-Fi PTT（M5Atom 等外部デバイス） | ○ | × |
| FT8 / FT4（サーバーサイドデコード） | ○ | × |
| FT8 / FT4（ローカルデコード ※3） | × | ○ |
| APRS ビーコン送信 | ○ | ○ |

○: 対応　△: 一部対応（制限あり）　×: 非対応

**※1** CI-V 接続時の CW 送信方式はリグの BK-IN 状態により自動選択：
- BK-IN ON → IC-705 内蔵キーヤーに文字列を直接送信
- BK-IN OFF → PTT per element（符号要素ごとに PTT 制御）

**※2** CI-V 直結での打鍵：CW は Wi-Fi モードの Wifi_Rig_CW Server へ送ります（v5.02。実機では未確認）。FM・D-STAR はアプリが作る 700Hz のトーン（F2A）で送ります。CQ リピートは ※1 と同じ方式です。

**※3** CI-V モード時に iPhone 上の ft8lib（C ライブラリ）でオンデバイスデコード。Pi 不要。

---

## 主な機能

### 基本制御
- 受信周波数・モード・Sメーターのリアルタイム表示（200ms ポーリング）
- 周波数変更（ステップ: 1Hz / 10Hz / 100Hz / 500Hz / 1kHz / 5kHz / 10kHz / 20kHz）
- モード・送信出力・スケルチ・フィルタ幅の変更
- ノイズリダクション（レベル 0〜5）

### 音声
- 受信音声のスピーカー再生（サンプリングレート選択可）
- PTT ON/OFF ＋ マイク音声のリアルタイム送信
- Wi-Fi PTT（M5Atom 等の外部デバイス経由）
- CI-V 直接接続時も受信音声・マイク送信に対応（RS-BA1互換プロトコル）

### CW
- CW デコード（受信音声から最大5局同時・リアルタイム表示）
- **CW ニューラル補完（DeepCW）**：DSP の読みをすぐ表示し、DeepCW（端末内の Core ML モデル）の読みで置き換え（デコード開始から約 12 秒後から）。自信の低い文字は灰色
- CW 送信（テキスト入力、WPM 調整、プリセットメッセージ）
- CQ リピート（回数・インターバル設定）
- ローカルサイドトーン生成（Pi側送信と独立したタイミング管理）
- **BLE CWキーヤー対応**（DualKey-BLE / RemoteKeyer-BLE）
- **USB-NCM CWキーヤー中継**（AtomS3 Lite を iPhone に USB で直結し Pi ブリッジへ中継）
- FM-CW モード（FM時はPTT per element に自動切替）
- CI-V 接続時は IC-705 内蔵キーヤーまたは PTT-per-element で送信

### FT8 / FT4
- **サーバーサイドデコード（Raspberry Pi モード）**: Pi 上の `mfsk-decode`（mfsk-core v0.18.0）が15秒ごとにデコード、SSE でリアルタイム配信
- **ローカルデコード（CI-V モード）**: ft8lib（C ライブラリ）による iPhone 上でのオンデバイスデコード（Pi 不要）
- FT8 メッセージタップで TX 欄に自動入力（CQ→応答、レポート→RR73、RR73→73）
- QSO ログ（ADIF エクスポート対応）
- TX前後の周波数・モード自動保存・復元

### APRS
- APRSビーコン送信（GPS対応・手動座標入力も可）
- コールサイン・SSID・パス・シンボル・コメント設定
- 送信間隔・ボーレート（1200 / 9600）設定

### POTA / SOTA 連携
- **メモリ/スポットダイアログ**: POTAスポット・SOTAスポットをリスト表示し、タップで周波数・モードを自動設定
- **POTA ハンターログ取得**: pota.app へのログインを仲介し、ハンターの活性化履歴を取得
- **SP2ALERT 連携・URL スキーム**: POTA/SOTA スポット通知アプリや他のアプリ・ブラウザから `wifirigctrl://setfreq` で周波数・モード・相手のコール/番号を自動設定（仕様は `URL_SCHEME.md`）

### 接続
- 複数プロファイル対応（接続先ごとに保存・切替）
- API キー認証
- mDNS（.local ホスト名）対応
- WireGuard VPN 経由のリモートアクセス対応
- ネットワーク自動検索（UDP ブロードキャストで同一ネットワーク内の Pi を自動発見）

### その他
- 管理画面（Piサーバーファームウェア・CWブリッジ・セットアップスクリプトのアップロード）
- デモモード（ハードウェアなしで全画面を確認可能）
- 画面常時点灯オプション
- 日本語 / 英語 対応（ローカライズ済み）

---

## プロジェクト構成

```
WifiRigCTRL_iOS_5.02/
├── WifiRigCTRL/
│   ├── WifiRigCTRLApp.swift          # アプリエントリポイント
│   ├── ContentView.swift             # ルートナビゲーション
│   ├── SplashView.swift              # 起動画面
│   ├── ConnectView.swift             # 接続設定画面（ネットワーク自動検索付き）
│   ├── RigSelectView.swift           # リグ選択画面
│   ├── MainControlView.swift         # メインコントロール画面（POTAスポット呼び出し含む）
│   ├── CwView.swift                  # CW送信画面
│   ├── Ft8View.swift                 # FT8/FT4画面（SSE + ローカルエンジン切替）
│   ├── Ft8LocalEngine.swift          # FT8ローカルエンジン（CI-Vモード、ft8lib使用）
│   ├── AprsSettingsView.swift        # APRS設定画面
│   ├── BleKeyerView.swift            # BLE CWキーヤー設定
│   ├── UsbRelayView.swift            # USB-NCM CW中継設定画面
│   ├── PttSettingsView.swift         # PTT設定画面
│   ├── ProfileListView.swift         # プロファイル管理
│   ├── AdminView.swift               # 管理画面
│   ├── AboutView.swift               # バージョン情報
│   ├── PotaHuntLogView.swift         # POTAハンターログ取得画面
│   ├── MainViewModel.swift           # メインViewModel（全状態管理）
│   ├── RigConnection.swift           # Hamlib HTTP API クライアント
│   ├── CivService.swift              # CI-V (RS-BA1互換) 直接接続
│   ├── AudioRxService.swift          # 受信音声ストリーム
│   ├── AudioTxService.swift          # 送信音声ストリーム
│   ├── PttService.swift              # Wi-Fi UDP PTT
│   ├── CwBleService.swift            # BLE CWキーヤー (Nordic UART)
│   ├── UsbRelayService.swift         # USB-NCM CW中継（AtomS3 Lite Client⇔Pi）
│   ├── CwAudioStream.swift           # CW 700Hz サイドトーンストリーム
│   ├── CwDecoder.swift               # 受信音声→モールス符号デコーダ
│   ├── HunterStore.swift             # POTAハンターデータ永続化
│   ├── LocationService.swift         # GPS位置情報
│   ├── PiProxySchemeHandler.swift    # FT8 WebView プロキシ
│   ├── NetworkDiscovery.swift        # UDP ブロードキャストによる Pi 自動検索
│   ├── ProfileConfig.swift           # プロファイル定義・永続化
│   ├── Models.swift                  # データモデル・定数
│   ├── WifiRigCTRL-Bridging-Header.h # ft8lib Objective-C ブリッジヘッダ
│   ├── ft8lib/                       # FT8デコードCライブラリ（ft8_lib ベース）
│   └── Localizable.xcstrings         # 多言語リソース（日本語・英語）
├── AppStore_Listing_Draft.md         # App Store 掲載情報下書き
├── LICENSES.md                       # 使用ライブラリのライセンス
└── PRIVACY_POLICY_iOS.md             # プライバシーポリシー
```

---

## 接続フロー

```
iPhone
  │
  ├─[Raspberry Pi モード]── HTTP/UDP ──► Raspberry Pi Zero 2W
  │                                          │
  │                                     Hamlib/rigctld
  │                                     FastAPI サーバー v5.02
  │                                          │
  │                                     mfsk-decode (mfsk-core)  ← 15秒ごとにFT8デコード
  │                                          │
  │                                       無線機 (CAT)
  │    FT8デコード結果 ──SSE──► iPhone (Ft8View)
  │
  ├─[CI-V 直接モード]── TCP (RS-BA1互換) ──► IC-705 / IC-9700
  │                          Port 50001/50002/50003
  │                               │ RX音声/TX音声/制御
  │                               └─► FT8ローカルエンジン（ft8lib）
  │
  ├─[BLE CWキーヤー]── Bluetooth LE (Nordic UART) ──► DualKey-BLE / RemoteKeyer-BLE
  │                                                        │
  │                                                   UDP ──► Raspberry Pi CW Bridge
  │
  └─[USB-NCM CWキーヤー中継]── USB-NCM (UDP 8888) ──► AtomS3 Lite (Client FW)
                                     │
                               WiFi (UDP 8889) ──► Raspberry Pi cw_bridge_ncm.py
                                                        │
                                                   NCM (UDP 8888) ──► AtomS3 (Server FW)
```

---

## Raspberry Pi セットアップ

### クリーンインストール後の初回セットアップ（SETUP 画面を使用）

> **前提**: Raspberry Pi に Raspberry Pi OS がクリーンインストールされていること。Pi が iPhone と同じ Wi-Fi ネットワークに参加しており、SSH が有効であること。

1. アプリを起動し、接続設定画面（CONNECT 画面）を開く
2. 画面右上のメニュー → **「Pi Setup (SSH)」**をタップ
3. 以下の項目を入力する:

   | 項目 | 説明 | 例 |
   |---|---|---|
   | IP / Host | Pi の IP アドレスまたはホスト名 | `192.168.1.100` / `raspberrypi.local` |
   | SSH User | SSH ユーザー名 | `pi`（デフォルト） |
   | SSH Password | SSH パスワード | `raspberry`（デフォルト） |

4. **「Run Setup」をタップ**
   - GitHub から最新サーバーファイルを自動ダウンロード
   - Hamlib・FastAPI・Direwolf 等を自動インストール
   - systemd サービス（fastapi）を設定・起動
   - ⚠ **実行中は画面 OFF・他の画面への移動をしないでください**（Pi Zero 2W は **5〜10 分**かかります）
5. 完了後、mfsk-decode バックグラウンドビルドが自動開始される（**10〜20 分**）
   - Admin 画面の「mfsk Build Log」ボタンで進捗を確認できます
6. Pi が再起動したら利用開始できます

### 既存環境のアップグレード

接続設定画面のメニュー → **Admin** → **「Update Pi」**ボタンをタップ。
最新の `api.py` と `create_api.sh` が Pi に送信され、FastAPI が再起動します。

| アップグレード元 | 方法 |
|---|---|
| v3.00 以降 | Admin 画面の「Update Pi」ボタンで自動更新 |
| v2.02 以前 | SETUP 画面から再セットアップを推奨 |

---

## ビルド方法

1. Xcode 15 以上で `WifiRigCTRL_iOS.xcodeproj` を開く
2. Signing & Capabilities で開発者アカウントを設定
3. ターゲットデバイスを iPhone / iPad に設定してビルド

Swift Package Manager で Citadel（SSH クライアント、MIT）を使用（初回ビルド時に Xcode が取得）。CocoaPods は不使用。  
CW のニューラルモデル `cw_deepcw.mlpackage`（DeepCW、MIT）は Core ML 形式でアプリに同梱（追加のパッケージは不要）。  
ft8lib は C ライブラリとして `ft8lib/` に同梱、`WifiRigCTRL-Bridging-Header.h` 経由でブリッジ。

---

## 通信ポート一覧

| 用途 | プロトコル | デフォルトポート |
|---|---|---|
| Hamlib FastAPI | HTTP | 8000 |
| 受信音声ストリーム | HTTP (chunked) | 50000 |
| Wi-Fi PTT (M5Atom) | UDP | 8888 |
| CW Bridge (BLE中継) | UDP | 8889 |
| CI-V 制御 (IC-705) | TCP | 50001 |
| CI-V 音声 TX | TCP | 50002 |
| CI-V 音声 RX | TCP | 50003 |
| USB-NCM (AtomS3 Client) | UDP | 8888 (NCM NIF) |

> **v3.00 変更点**: WebFT8 HTTPS サーバー（ポート 8443）を廃止。FT8デコード結果は FastAPI（ポート 8000）の SSE エンドポイント `/ft8/rx_msgs` で配信。

---

## プライバシー

- 広告・使用状況のトラッキング: **なし**
- 開発者のサーバーへのデータ送信: **なし**。POTA・SOTA・eQSL などの外部サービスとは、利用者がその機能を使ったときだけ通信します（詳しくは `PRIVACY_POLICY_iOS.md`）
- 位置情報: APRSビーコン送信時のみ使用（ユーザーが明示的に許可した場合）
- マイク: PTT送信中にのみ使用（録音・保存なし）

詳細は [PRIVACY_POLICY_iOS.md](PRIVACY_POLICY_iOS.md) を参照。

---

## 関連リポジトリ・リンク

- **Raspberry Pi サーバー / ファームウェア**: https://github.com/ji1ore/Wifi_Rig_CTRL
- **Android版**: `Wifi_RIG_CTRL_ForAndroid_3.05`（本アプリのAndroid対応版）

---

## Wifi_Rig_CW との関係

**Wifi_Rig_CW** は、M5Stack デバイスに書き込む CW キーヤーのファームウェアプロジェクトです。  
本アプリはこのファームウェアが動作するデバイスと **USB-NCM または Bluetooth LE** で接続し、CW キー信号を中継します。

### 対応デバイスとファームウェア

| デバイス名 | ハードウェア | 接続方式 | ファームウェア |
|---|---|---|---|
| **DualKey-BLE** | M5AtomS3 (AtomS3) | Bluetooth LE | Wifi_Rig_CW_DUALKEY v1.43 |
| **RemoteKeyer-BLE** | M5StackCore 等 | Bluetooth LE | Remotekeyer_M5Stack_Server v1.43 |
| **AtomS3 Lite Client** | M5AtomS3 Lite | USB-NCM | Wifi_Rig_CW（Client FW） |

### 動作の流れ（BLE）

```
パドル / 電鍵
      │
      ▼
DualKey-BLE / RemoteKeyer-BLE (M5Stack)
      │  Bluetooth LE (Nordic UART Service)
      ▼
WifiRigCTRL (iPhone)   ←── 本アプリ
      │  UDP (ポート 8889)
      ▼
Raspberry Pi (cw_bridge.py)
      │  CAT / シリアル
      ▼
無線機
```

### 動作の流れ（USB-NCM）

```
パドル / 電鍵
      │
      ▼
AtomS3 Lite (Client FW)
      │  USB-NCM / UDP (ポート 8888)
      ▼
WifiRigCTRL (iPhone)   ←── 本アプリ (UsbRelayService)
      │  Wi-Fi UDP (ポート 8889)
      ▼
Raspberry Pi (cw_bridge_ncm.py)
      │  NCM / UDP
      ▼
AtomS3 (Server FW)
      │  CAT / シリアル
      ▼
無線機
```

iOS は USB CDC 非対応のため USB-NCM（Ethernet over USB）を使用。  
Android 版は USB CDC 直結（DualKey USB モード）も対応。

---

## バージョン履歴

### v5.02（2026-12-29・build 106）
**CW の打鍵**
- 新しい打鍵の方法「リグの USB へ直接」：CAT とは別の USB ポートの RTS／DTR で CW を打鍵できます（Pi 経由。PC キーイング）。Wifi_Rig_CW Server が無くてもパドルで打てます。FTX-1F（RTS）で動作を確認しています
- CI-V 直結でも、パドルで CW を打てるようにしました。打鍵だけを Wi-Fi モードの Wifi_Rig_CW Server へ直接送ります（Pi 不要。接続先はキーヤー欄で指定）
- F2A Keyer Link（USB の電鍵インターフェース。頒布準備中）に対応しました。Pi 経由では CW の打鍵に、FM・D-STAR では F2A に使えます。CI-V 直結の FM では Link とアプリだけで打てます。キーヤーの種類（自動／縦振れ電鍵／Iambic A／Iambic B）はメイン画面で選べます
- Wifi_Rig_CW クライアント Ver1.44（ATOM S3 Lite／Chain DualKey）と USB でつながります。iPhone・iPad も USB ケーブルで使えます（ファームは GitHub の ji1ore/Wifi_Rig_CW と M5Burner で順次公開）
- メイン画面のキーヤー欄から、打鍵に使う Pi のポートを選べるようにしました。リグで使用中のポートが分かり、選んだ後に使えるかどうかを表示します。打鍵の方法・ポート・バッファ（BLE Delay）は、プロファイルごとに保存します
- アプリ内マニュアルに「CW の接続方法」を追加しました（方法の選び方、機器ごとの手順、外出先での遅れの調整、困ったとき）。PDF 版も GitHub に置いています
**CW 自動応答・受信デコード**
- レポートの交換中は、相手が BK／K で渡してくるのを待ってから返すようにしました。文の途中で返すことや、「5NNBK」のようにつながった語や後ろの雑音のために返事が遅れることを減らしました
- HUNT：相手のコールが途中で切れて読まれても（JK1AZ と T/1 など）、つなげて対象局と分かるようにしました。「TU E E」の締めの後にも呼びます。閉局（CL）のときは呼びません
- FT8（CI-V 直結）：送信を始めた後に相手の応答が読めたら、同じ送信枠の中で次の文に出し直します（FT8 は 2.5 秒、FT4 は 1 秒まで。Pi 経由は対応済み）。送信が次の受信に食い込んで、返事を聞き逃すことがあった問題も直しました
- チューナー：リグに機能がない、またはつながっていないときは、操作したときに画面に表示します
- FT8（CI-V 直結・iOS）：返信文の宛先と送信元が逆になる、R 付きレポートを認識しない、RR73 に 73 を返さない問題を修正
- CW 受信デコードに「ノイズレベル」を追加しました（初期値 OFF）。デコード欄の NL から設定すると、それより弱い音はデコードせず、信号がないときに意味のない文字が並ぶのを減らせます。設定はプロファイルごとに保存します
**変調入力（アイコム機）**
- アイコム機の変調入力（MOD Input）を自動で切り替えられるようにしました（設定画面のスイッチ。初期値は OFF）。リグのメニューで設定し直す必要がなくなります
- Pi 経由では、接続中は音声＝MIC+USB、データ＝USB にします。通信が 30 秒途絶えると、Pi が変調入力を接続前の設定に戻します
- CI-V の Wi-Fi／LAN 直結では、アプリから音声や F2A を送る間だけ音声側を Wi-Fi にします。切り替えられないときは、無変調の電波を出さないよう送信を止めます
- 対象：IC-705 / IC-905 / IC-9700 / IC-7610 / IC-7300MK2 / IC-7110（IC-7300 は Pi 経由のみ）。Bluetooth の CI-V と他社機では何も変えません
- 「終了」ボタンを付けました。変調入力を接続前の設定に戻してから切断し、戻ったかどうかを表示します（戻すのは自動切り替えが ON のとき）
**Main／Sub 機（FTX-1・IC-7110・IC-9700・IC-7610）**
- 周波数の右下に「DW ON／OFF」ボタンを付けました。リグの2波受信（デュアルワッチ）を切り替えます。OFF にすると MAIN だけになり、SUB の音と表示が消えます
- FTX-1 などの VFO ボタンは、Main ⇔ Sub の切り替えになりました（以前は Main → M/S → S/M）
- IC-9700・IC-7610：Pi 経由で周波数が表示されない問題を修正し、Main／Sub の切り替えに対応しました（実機では未確認）
**Pi・M5**
- Pi API を 5.02 に更新（アプリ更新後に Admin → Update Pi が必要）。Update Hamlib は不要です（v5.00 で IC-7110 用に実行していない場合を除く）。mfsk-core は 0.18.0、M5 ファームウェアは 4.21 のまま
- Update Pi で、CW の打鍵を中継するプログラム（cw_bridge.py）も更新するようにしました

### v5.00（2026-12-29・build 100）
**IC-7110**
- Icom IC-7110 に対応しました（Pi 経由・CI-V 直結）。Hamlib がまだ IC-7110 に対応していないため、Pi 側に専用の定義を追加しています。Pi 経由で使うには、アプリ更新後に Update Pi と Update Hamlib を1回ずつ実行し、リグ一覧から IC-7110 を選んでください（CI-V アドレスは初期値の BA）
- VFO ボタンで MAIN／SUB を切り替えます（タップ）。長押しで MAIN と SUB の中身を入れ替えます。選んでいない側の周波数も表示し、リグ側で切り替えても追従します。SUB を使うにはリグのデュアルワッチを ON にしてください
- IC-7110 はスプリット時を除き MAIN でしか送信しないため、SUB を操作している間はアプリの PTT・CW 定型文・自動応答の送信を止めます（表示と違う周波数で送信しないため）
- D-STAR（DV）：コールサイン設定・受信コールの表示に対応。Pi 経由でも CI-V ブリッジは不要です
- IC-7110 対応は新しく、実機でまだ確認できていない機能があります。気づいた点があればお知らせください

**FT8／FT4**
- 送受信履歴：FT8 画面の「履歴」ボタンで、送受信したメッセージを期間を指定して見られます（端末に90日保存）
- 登録漏れの補完：RR73 まで進んだのにログに無い交信を履歴から探して、ログに登録できます
- 自動 QSO のログを、RR73 を送ったとき（または受けたとき）に記録するようにしました。相手の 73 を受信できないと残らないことがありました

**CW**
- 送信から受信への戻りを短縮：Pi 経由の定型文送信で、送信時間を符号の長さから正確に計算するようにしました。短い文で 1〜2.5 秒ほど長く「送信中」のままになることや、0 や 9 の多い文が途中で切れるおそれを解消しました
- BK-IN の長押しで、リグが受信に戻るまでの設定（フル／セミの短点数）を選べます（Pi 経由の Icom 機）
- FTX-1：Pi 経由で CW の定型文が送信されなかった問題を修正（リグの TEXT メモリー5 に書き込んで再生します。リグの BK-IN を ON にしてください）

**D-STAR・ノイズ低減**
- D-STAR の設定画面に「最新の一覧を取得」ボタンを追加：アイコムのページをアプリ内で開き、注意事項に同意してダウンロードすると、レピーター一覧をそのまま取り込みます。取り込んだ一覧の版も表示します
- レピーターを設定したとき、シフト方向（DUP）が正しくリグに入らず、シンプレックスなどになる問題を修正。設定後にリグから読み戻して結果に表示します（IC-7110）
- IC-7110 では、一覧からレピーターを選ぶだけで、周波数・DUP・R1／R2 をまとめて設定します。リグから読んだ DUP の方向を、メイン画面の周波数の右上に表示します
- IC-7110 の D-STAR で、PTT を離したあとにレピーター名などの表示が消え、受信コールやメッセージが出ないことがあった問題を修正
- レピーター一覧の読み込みを改善：D-STAR 以外の局を除き、ゲートウェイの無い局で R2 に誤った値が入らないようにしました
- NR（ノイズリダクション）は FM・D-STAR と FT8／FT4・RTTY の画面で自動で OFF にし、他のモードに戻すと元の設定に戻します。FT8／FT4・RTTY の画面を開くと CW デコードも OFF にします

**受信音・その他**
- 受信音が急に大きくなったとき、再生する音だけを一定の大きさに抑えるようにしました（普段の大きさの音とデコードには影響しません）
- PTT を離した直後に、話し終わりが切れることがあった問題を修正（Pi が最後まで再生してから送信を止めます。離してから送信が止まるまで 0.5〜1 秒ほどかかります）
- アンテナチューナーが使えないとき（つながっていない場合など）は、TUNER の表示を OFF に戻して知らせます
- CI-V 直結（Icom）で、CW の送信周波数のずらしが正しく設定されない問題を修正
- アプリを入れ直した直後の起動で、iCloud の応答を待って止まることがあった問題を修正

**VPN（WireGuard）**
- VPN の接続中に、約2分おきに 10〜15 秒ほど音や操作が止まることがある問題への対策：これから作る VPN 設定に PersistentKeepalive を入れないようにしました
- 既に VPN を設定済みの方は、WireGuard アプリのトンネルの編集で「持続的キープアライブ」の 25 を消して空欄にし、トンネルを一度 OFF にしてから ON にし直してください（VPN の作り直しは不要）

**Pi・M5**
- Pi API を 5.00 に更新（アプリ更新後に Admin → Update Pi が必要）。mfsk-core は 0.18.0、M5 ファームウェアは 4.21 のまま
- 同じリグにつなぎ直したとき（2台目の端末からつないだときなど）、モード一覧から D-STAR や C4FM が消えることがあった問題を修正

### v4.50（2026-12-23・build 97）

- CQ 後の呼び出し局の一覧：AUTO RUN で CQ の後に待つ間、帯域スキマーでも呼び出し局を1局ずつ読み、状態欄の下に強い順に並べます。タップでその局にレポートを送ります。何も操作しなければ一番強い局に返します（RIG CONNECT 画面で OFF にできます）
- 非定型な内容への返答：相手のリグ・出力・アンテナ・天気の質問や締めの挨拶を見分け、「文面」の自局の情報（空欄の項目は送らない）から返答します。送る前に確認するかどうかを RIG CONNECT 画面で選べます。端末内の処理だけで、有償の AI は使いません。デコードには関与しません
- 相手がまだ打っている途中で返答を始めないようにしました（最後の語だけでなく最後に受信した符号からも終わりを判定。弱い雑音の符号は数えません）
- 締めの文の最後に「E E」を付けます。TU の後は数秒待って次の CQ に移ります（その間に打ち始めた局には返します）
- 前の局の締め（TU 73 E E）のすぐ後に呼んできた局にも返します
- 頭の1文字が欠けたコール（FM で起きやすい）は DeepCW の読みを使い、自局コールの一部に ? が付いた聞き返し（I1OR? など）には自局コールを送り直します。DeepCW だけが読んだ雑音のようなコールは2回聞こえるまで使いません
- コールの訂正と確認（R／TU）が同時に来たときに、レポートを送り続けていた問題を修正
- AUTO RUN／AUTO HUNT の二重押しで CQ が二重に出ていた問題を修正
- DeepCW の表示で、呼んできた局のコールを、同じ送信にあった自局コールに書き換えて表示することがあった問題を修正
- F2A（FM の CW）：送信の頭に 0.4 秒の無音を入れ、相手の VOX が戻るのを待ってから返答します
- CW スキマー（新機能）：CW 画面の S メーターをタップで、帯域内の複数の CW 局を同時にデコード（DistillCW、端末内）。行のタップでその局へ、長押しで DX 欄へ入れる／AUTO HUNT。受信中の局が送信をやめると、まだ確定していない最後の文字を薄紫で先に表示（表示だけ）
- 非定型な内容のうち分類できないものは、対応機種では端末内の AI（Apple Intelligence）にも聞きます（通信なし）
- 英語表示で、SSTV 送信と固定 IP 設定のボタンが日本語のままだった問題を修正
- Pi API は 4.25 のまま（Update Pi は不要）。mfsk-core は 0.18.0、M5 ファームウェアは 4.21 のまま

### v4.25（2026-12-21・build 95）

- CW 送信画面に AUTO RUN／AUTO HUNT／自動停止／文面 を追加。受信デコードの結果を使って簡単な交信に自動で応答します（判定は Android 版と同じ）
- RUN：CQ を出し、呼んできた局にレポート（相手のコール UR 599 … BK）を送り、相手の確認（R TU／599）で「TU 自局コール」を送ってログに残します。相手の「TU TU 73 EE」を聞いたらすぐ次の CQ
- HUNT：DX 欄の局（空なら CQ を出している局）が受付状態になったら「自局コール K」で呼び、レポート交換のあと「TU 73」で締めます
- 確信の持てないコールは部分コール＋? や QRZ? で聞き返します。DeepCW の読みも判定に使います
- 聞き返しを経た交信は「要確認」としてログに残し、eQSL／Smart HAMLOG へは自動送信しません
- 運用者が見ている前提の機能です。操作が10分ないと止まり、自動で10交信続くと確認待ちになります。状態欄の長押しで判定記録を表示
- DX ボタン：UR 599 の前に相手のコールを入れます（CQ／ANS 共通。自動応答のレポートにも反映）
- デコード欄の水色コールを長押しで DX 欄に入れられます
- コメントに QRT（運用終了）とあるスポットに赤い QRT マークを付けて薄く表示（POTA／SOTA 一覧・バンドスコープ）
- Pi 経由：自局の送信が周期の境界をまたぐと相手の返信周期を捨てていたため、同じ文を送り続けて次に進まないことがありました。録音を続けて返信を復号し、遅れて始まった送信は周期内に収まるよう頭を詰めます
- CI-V 直結：交信中は速い復号（ft8_lib）で次の送信文を決めます
- Pi API を 4.25 に更新（アプリ更新後に Admin → Update Pi が必要）。mfsk-core は 0.18.0 のまま。M5 ファームウェアは 4.21 のまま

### v4.24（2026-12-14・build 94）

- **CW のニューラル補完（DeepCW）の確定を早くした。** DeepCW が読み直す範囲を 12 秒 → 8 秒、読み直す間隔を 1 秒 → 0.5 秒にし、窓の終わりの 1 秒前で確定する。DSP より約 1〜2 秒遅れで確定する（約 1.5 秒早い）。録音・合成信号 7 種類（オンエア強・パイルアップ・W1AW −9dB／フェージング・ICOM 実録・JR9HET/9 実録・QSO 合成 −9dB）の評価で平均 77.2% → 78.2%。iOS は Core ML のモデル（`cw_deepcw.mlpackage`）を 8 秒入力（534 フレーム）に作り直し、デコード開始から約 8 秒後に DeepCW の読みが出始める（これまでは約 12 秒後）。変換後のモデルは ONNX 版と出力が一致することを確認（最大差 0.017、最尤文字は全フレーム一致）。
- **FT8：mfsk-core 0.18.0。** CI-V 直結時に使う mfsk-core（JL1NIE局、Web 部品）を 0.18.0 のスナップショット `v1-69736292f67c3fad` に更新し、読み込み前の SHA-256 照合の値も更新（変わったのは `ft8_web.js` と `ft8_web_bg.wasm`）。Pi 側の mfsk-core も 0.18.0 に更新。
- About の Pi 情報に、実際にビルドできた mfsk-core の版を表示（未ビルドは `not built`）。これまでは api.py に書いた版を出していたため、ビルド失敗でも新しい版に見えていた。
- **Pi API を 4.24 に更新（Admin → Update Pi が必要。FT8 デコーダの再ビルドに 15〜30 分）。** M5 は v4.21 のまま。

### v4.23（2026-12-11・build 93）

- **CW 受信デコードにニューラル補完（DeepCW）を追加。** 公開モデル DeepCW（e04/deepcw-engine、MIT）を同梱し、端末内だけで動かす。表示は 2 段で、上の段は DSP の読みを下線付きですぐに出し、DeepCW が同じ音声を 12 秒の範囲で読み直した結果で置き換える。下の段（緑）は DSP の読みと dit/dah 符号。灰色＝自信が低い読み、水色＝スポット・ログの候補で音声でも確認できたもの、琥珀色＝候補に読み替えた語。単語の区切りも QSO の語・コールサイン・番号に合わせて切り直す。iOS は Core ML で動かすため、デコード開始から約 12 秒後に DeepCW の読みが出始める（Android は約 1 秒後）。
- **DSP デコードの改善。** 文字の先頭の短点を雑音として捨てる誤り（J→O、1→MM、R→N）と、無信号のあとで先頭の要素が引き伸ばされたときの読み違い（J→B／MM）を減らした。弱い信号の単語を辞書の語に置き換える処理（オレンジ表示）は止めた。
- **メイン画面に選択中の相手**（コールサイン・POTA/SOTA 番号・公園/山岳名）を表示。クリアボタンでメイン・CW TX・RTTY の相手とログのプリフィルをまとめて消せる。
- **Smart HAMLOG 連携**：送信成功の判定を 2xx かつ `status: created` に、ADIF に `STATION_CALLSIGN` を追加、接続テストで理由（キー・アドレス・回数上限・通信不可）を出し分け、まとめて送るときは 0.6 秒間隔・429 は `Retry-After`（ないときは 60 秒）待って再送、表記を「Smart HAMLOG」「Cloudlog 互換の受け口」にそろえた。
- **URL スキーム `wifirigctrl://setfreq` を公開仕様に**（GitHub の `URL_SCHEME.md`）。値の名前と意味は今後も変えない。
- Pi API は 4.22 のまま（Update Pi 不要）。M5 は v4.21 のまま。

### v4.22（2026-12-03・build 92）

- **Pi に接続できなくなる問題を修正（Pi 側）。** RTTY 受信の接続が切れて再接続を繰り返すうちに、Pi の音声配信スレッドが自分自身とロック待ちで止まり（GC で同じスレッド上にジェネレータの後始末が走り、同じロックを二重に取りに行く）、以後の同期 API 用スレッドが使い切られて `/rigs` を含む接続が 10 秒でタイムアウトしていた。ロックを再入可能にし、ロック保持中のキュー操作をやめ、購読のロック待ちに上限を設けた。
- RTTY 受信のサーバー側待ち受けに 1 秒タイムアウトを追加（処理スレッドが死んでもワーカーを返す）。
- Pi のスレッドプール上限を 40 → 100 に拡大（起動ログに `[lifespan] thread pool limit -> 100` が出る）。
- **Pi API を 4.22 に更新（Admin → Update Pi が必要）。** アプリ側の変更は期待 API バージョンの更新のみ。

### v4.21（2026-12-02・build 91）

- **周波数表示**：大きい周波数の左上に選択中のVFO（A / B / Main / Sub）、右下に反対側の周波数・モードを小さく表示（Pi 経由は Pi API 4.21 が必要。Main/Sub 機は2波表示のときのみ。CI-V 直結は Icom の CI-V コマンドで反対側を読む）。
- マクロパッド：「Macro Pad Keys」画面で、ショートカットキーを使うかどうか(オフにするとパッドは通常のキーボードとして動く)と、効く画面(メイン画面のみ／すべての画面)を選べるようにしました。すべての画面にした場合、メイン画面以外ではノブ=周波数のUP/DOWN、モード・SPK・VFOのキーが使えます(PTTと項目の選択はメイン画面のみ、文字入力中は無効)。
- アプリの表示言語を Pi に伝え、Pi から届くメッセージ・ログ（セットアップ・更新・エラー）もアプリと同じ言語（日本語／英語）で表示。
- FT8：Pi 経由の CQ AUTO で /1 などの複合コールの相手のとき進まない問題、RR73 の後に 73 を送らずに終わることがある問題を修正。
- mfsk-core を v0.17.0 に更新（Pi 側は Update Pi 後に mfsk-decode を自動再ビルド。CI-V 直結の WASM 版は版を固定したスナップショット v1-b3258f8fd08d0931 を SHA-256 照合して使用）。
- CI-V 接続の IP アドレス・ユーザー名・パスワード・ポートが保存されず、接続画面を開き直すと元に戻る問題を修正。起動画面にバージョンを表示。
- **Pi API を 4.21 に更新（Admin → Update Pi が必要）。**

### v4.20（2026-12-02・build 90）

**マクロパッド / 外部キーボード対応（目玉）**
- USB/Bluetooth のマクロパッドやロータリーエンコーダーでメイン操作画面を操作できます。ノブ＝選択中項目の UP/DOWN、その他のキーは項目選択・モード・SPK・PTT・VFO に割り当て可能。
- 初期割り当て: キー1=CW / 2=FM / 3=STEP / 4=SPK / 5=PTT / 6=FREQ、ノブ=UP/DOWN、ノブ押し=次の項目。「Macro Pad Keys」画面の Input Test で押したキーを確認できます。
- **物理キーボード接続中も画面キーボードを表示**：iOS は物理キーボード（マクロパッド等）接続中はシステムのキーボードを出さないため、文字入力欄でアプリ独自の画面キーボード（英数字・記号）を画面下に表示。「小さく」で帯表示、⌄ で閉じる。

**APRS**
- CI-V 直結（Pi なし）でもスマホ単体で APRS を送受信（RS-BA1 音声）。
- Pi 上の自作 APRS 受信デコーダ（DireWolf 不要・1200/9600bps）に対応。受信方式を 自作 / DireWolf / OFF から選択。ステレオで Main/Sub 両方をデコードするため、FTX-1 の M/S 表示・Sub 別周波数でも受信できます。
- CI-V 接続時の APRS 表示を実際の速度（AP12）に修正。

**ACARS 受信（Pi 経由）**
- 131.450MHz の VHF ACARS を Pi で受信・デコードし、機体・メッセージを表示。

**Main/Sub 機（FTX-1 など）**
- 表示と操作側のずれ、MEM 選択が Sub 側に入る問題を修正。接続時にリグの表示をアプリに合わせます。

**安定性**
- Pi 経由で FTX-1 に接続した直後に「リグ切断」が出る問題を修正（接続処理の重複を防止）。
- CI-V APRS の送信が時々出ない問題、CI-V 再接続時の不具合を修正。
- Pi の rigctld 二重起動、CW キーヤー中継が CAT ポートを占有する問題を修正（Pi 側）。

**その他**
- CI-V 直結 FT8 のデコーダ（mfsk-core、実行時読み込み）について、読み込む前に配布ファイルを SHA-256 で照合し、一致した場合のみ使用するようにしました。WKWebView は非永続データストアを使い、端末にキャッシュしません（照合できない・圏外の時は同梱の ft8_lib で復号）。
- **Pi API を 4.20 に更新（Admin → Update Pi が必要）。**

### v4.11（2026-11-26・build 86）

**WireGuard セットアップの信頼性向上（目玉）**
- WireGuard 導入の前に、入力された DuckDNS のドメイン／トークンで実際に更新を試して検証。失敗（OK 以外）時は大きなアラートを表示してセットアップを中止し、インポート（続行）に進ませない。読み取りミスやトークン誤りにその場で気づける。

**DuckDNS 取り込みの改善**
- ドメイン欄・トークン欄にクリップボード貼り付けボタン（📋）を追加。カメラ読み取りでの UUID 誤読を回避。トークンは UUID を自動抽出、ドメインは `xxx.duckdns.org` を貼っても `xxx` のみ取り込み。
- ドメイン入力の正規化を追加（`http(s)://`・末尾 `/`・`.duckdns.org` を除去）し、二重ドメイン（`xxx.duckdns.org.duckdns.org`）を防止。

**ローカライズ**
- `knownRegions` に `ja` を追加（日本語が正しく同梱／表示されるよう修正）。アプリ内で日本語のみだった約 42 項目に英語訳を追加し、英語環境での表示を改善。

**その他**
- **Pi API を 4.11 に更新（Admin → Update Pi が必要）。** api.py に実機能変更（DuckDNS 検証＋正規化）あり。

### v4.10（2026-11-24・build 85）

**D-STAR テキストメッセージ対応（目玉）**
- 送信メッセージの設定に加え、受信した相手局のメッセージとコールサインを画面に表示。受信メッセージの履歴（受信のみ）を一覧表示。D★表示をタップして送信メッセージを編集。無信号が続くと受信表示を自動クリア。

**SSTV 画像の送受信（試作）**
- FM/SSB で写真を送信（Robot36 / Martin M1・M2 / Scottie S1・S2）し、受信画像をギャラリー表示。エンコード／デコードは Pi 側（pysstv / colaclanth-sstv、アプリ非同梱）。**本機能は試作（プロトタイプ）**で今後改善。送信画像のサイズを適正化。

**その他**
- D-STAR のモード遷移（DR／シンプレックス）を安定化。起動時にリグが DV のとき FM に戻すオプションを追加。
- FT8/FT4 デコーダ（Pi 側 mfsk-core）を v0.16.2 に更新。
- About「Open Source Licenses」に SSTV ライブラリを追記（pysstv=MIT、sstv/colaclanth=GPL-3.0・Pi 側で別プロセス実行・アプリ非同梱）。
- **Pi API を 4.10 に更新（Admin → Update Pi が必要）。**

### v4.03（2026-11-21・build 83）

**SETUP（SSH）画面の改善**
- 「ネットワークから Pi を検索」ボタンを追加。SSH（22番ポート）で同一 Wi-Fi 上を走査し、見つかった Pi をタップして IP を自動入力。セットアップ前の素の Pi でも検索可能。
- VNC デスクトップの既定を「無し（None）」に変更（必要なら XFCE / PIXEL を選択可）。
- アプリ側のみの変更。Pi API は 4.00 のまま（Update Pi 不要）。

### v3.32（2026-11-03・build 75）

**端末内蔵 FT8/FT4 デコーダを ft8_lib（MIT）に統一（ライセンス整理）**
- 端末内蔵の FT8/FT4 デコード・エンコードを ft8_lib（MIT）＋ kissfft（BSD-3-Clause）に統一し、GPL-3.0 の mfsk-core（MfskCore.xcframework）をアプリから除去しました。配布 IPA に GPL/コピーレフトのコードを含みません（App Store 配布に適合。実行コードの実行時ダウンロードも行いません）。CI-V ローカル FT8 は引き続き送受信できます。
- mfsk-core は Raspberry Pi サーバー側で引き続き使用します（別プロセス・アプリ非同梱、HTTP/SSE で通信）。
- オープンソースライセンス表記を追加（About 画面「Open Source Licenses」：ft8_lib=MIT、kissfft=BSD-3-Clause、SPM 依存一覧）。

**FT8 の自動 CQ 不具合を修正**
- FT8 画面を開いたときに意図せず CQ が送信され続ける不具合を修正。Pi 側 `/ft8/start` で前回セッションの送信/CQ/QSO 状態をクリアするようにしました。

**Pi API 更新（v3.32）**
- api.py を Android 埋め込み版・iOS 埋め込み版・FastAPI 配布版で v3.32 に統一。アプリ側の Pi API バージョン不一致チェックを v3.32 に更新。上記 CQ 修正はサーバー側のため、利用には Pi の更新（Admin → Update Pi）が必要です。

### v3.31（2026-11-02・build 74）

**CW 受信デコードの弱信号強化**
- 弱信号で無音に乗るノイズにより単語が繋がる問題を解消し、語間を正しく分離（opening フィルタ）。
- 速度（dit）推定を安定化し、長点が短点に化ける崩れを改善（robust-seed）。タイミング／推定レベルの改善のみで、辞書による過補正は行いません。

**リグ切断の誤検出を緩和**
- 受信音は来ているのに「リグ通信断（⚠）」が一時表示される問題を改善（Pi 側の無応答許容を 6→9 秒に延長＋クライアント debounce）。この改善には Pi の更新が必要です。

**DX コールサインの dit/dah プレビュー**
- DX 欄の下に送信符号（・－）を常時プレビュー。長さに応じてフォント自動調整・表示幅拡大。受信デコード中のコールサインをダブルタップで DX 欄へ。

**Pi API 更新（v3.31）**
- api.py を Android 埋め込み版・iOS 埋め込み版・FastAPI 配布版で v3.31 に統一。アプリ側の Pi API バージョン不一致チェックを v3.31 に更新。利用には Pi の更新（Admin → Update Pi）が必要です。

### v3.28（2026-10-30・build 72）

**API 整合・不具合修正**
- FT8 の PSKReporter ON/OFF が Pi に届かない問題を修正。正しいエンドポイント `/ft8/pskreporter` へ自局コール/グリッド付き JSON で送信するよう統一（Android・サーバと一致）。
- CW TX シフト時に送っていた未使用 API 呼び出し `/radio/set_cw_base_freq` を削除。サーバはキーオン時に現在の VFO 周波数を基準とするため、動作に影響はありません。
- api.py のエンドポイントを Android 埋め込み版・iOS 埋め込み版・FastAPI 配布版の三者で突き合わせ、クライアントが呼ぶ経路をすべてサーバ定義に一致させました。

**その他**
- バージョン表記を v3.28（build 72）に更新。
- **Pi API は v3.27 のまま変更ありません。本バージョンでは Pi の更新は不要です。**

### v3.27（2026-10-28・build 71）

**画面テーマ**
- 昼/夜（Day/Night）モードを追加（テーマ色ボタン長押しで切替）
- テーマ配色（OCEAN／AMBER／MONO／AQUA）を Android・M5Stack 共通のパレット定義から生成し、全画面で統一

**改善**
- CI-V 直結まわりの操作性を改善

**Pi API 更新（v3.27）**
- 受信音声のローパスを 3400Hz に調整（全二重ハウリング対策）
- api.py を Android 埋め込み版・iOS 埋め込み版・FastAPI 配布版で v3.27 に統一
- アプリ側の Pi API バージョン不一致チェックを v3.27 に更新。利用には Pi の更新（Admin → Update Pi）が必要です

### v3.26（2026-10-27・build 70）

**Pi API 更新（v3.26）**
- api.py を Android 埋め込み版・iOS 埋め込み版・FastAPI 配布版で v3.26 に統一
- アプリ側の Pi API バージョン不一致チェックを v3.26 に更新。利用には Pi の更新（Admin → Update Pi）が必要です

### v3.25（2026-10-25・build 69）

**新機能: バンドスコープ**
- 「Band Scope」画面を新設。任意のリグで使えるワンショット CAT スイープ（Pi 経由）と、ICOM CI-V ネイティブスコープ（27 00）に対応
- POTA/SOTA スポットをスコープ上に重ね表示
- バンドごとにスパン（表示幅）を記憶
- Pi に `/radio/scope/sweep` エンドポイントを追加

**SOTA / MEM SET**
- MEM SET の SOTA タブを復活（再表示）
- SOTA スポットの有効時間（時間）を RIG CONNECT 画面で調整できるように変更

**CW 送信**
- GL（グリッド）トグルで RST レポートに "/grid" を付加（長押しで自局グリッドを編集）
- 目盛り付き S メーター表示を追加
- SPK ボタンを追加
- MEM SET で CW メモリーを選択すると DX コールサインを自動入力

**受信音声（SPK）**
- 音量を約2倍に増強、レイテンシを低減
- キーイング後・MEM SET 後・Wi-Fi の瞬断後の復帰をより確実に（ウォッチドッグが短時間の途切れで正常なライブストリームを壊さないよう修正）

**バグ修正**
- FT-991A 系リグでモード変更時に周波数がずれる不具合を修正
- RTTY 入退室・メモリー呼び出しをまたいでも表示周波数を保持（Pi がモード設定後に VFO を再設定し、読み返しで検証）

**ログ / SOTA**
- 運用地の 6 桁グリッドを FT8 グリッドとログの My GL（ADIF MY_GRIDSQUARE、SOTA は 6 桁）へ自動反映
- ログの「Location」を現在の運用セッションから自動入力
- SOTA チェイサー CSV が S2S に対応

**Pi API 更新（v3.25）**
- api.py を Android 埋め込み版・iOS 埋め込み版・FastAPI 配布版で v3.25 に統一。create_api.sh の埋め込み api.py も同期
- アプリ側の Pi API バージョン不一致チェックを v3.25 に更新。利用には Pi の更新（Admin → Update Pi）が必要です

### v3.24（2026-10-18・build 65）

**バグ修正（接続直後の ⚠ 表示）**
- 接続直後に周波数表示の上へ ⚠（リグ通信断）が一時的に表示され、しばらくすると消える問題を修正
  - 接続操作のたびに Pi が rigctld を再起動しており、その数秒間 `rig_ok` が false になっていた。接続直後はリグから最初の正常応答が得られるまで（最長20秒）正常扱いにする（Pi 側 api.py の修正）

**Pi 連携（FTX-1 内蔵 APRS モデムの修正）**
- APRS 開始後に AP96→AP12 へ切り替えると、無線機の BEACON TYPE が AUTO から OFF になり APRS が送信されない問題を修正（Pi 側 api.py の修正）
  - EX/FA 設定コマンドを rigctld の常駐1接続で順序どおり送信し、応答を待たない形式（`W <cmd> 0`）に変更して rigctld の自動再起動による設定消失を解消
  - 開始時・AP12 切替時とも BEACON TYPE を読み返し、AUTO でなければ再設定
- FTX-1 の Main/Sub 切替（FR/VS）・ATU（AC）、FT-991 の BK-IN（BI）・ATU（AC）の設定コマンドも同じ方式（`W <cmd> 0`）で送るよう統一し、rigctld が約2秒ずつ塞がる・実行順が入れ替わる問題を解消
- Pi API を v3.24 に更新。Admin → Update Pi の実行が必要（更新するまでバージョン不一致の警告が表示されます）

### v3.23（2026-10-17・build 63）

**新機能：RTTY の Raspberry Pi 経由運用（minimodem）**
- Raspberry Pi 接続時、RTTY の送受信を Pi の minimodem 経由で実行。送信テキストは Pi 上で AFSK（Baudot）変調し PTT も自動制御、受信した RTTY 音声はアプリへストリーミング
- 従来のオンデバイス・ソフトウェア RTTY モデム（CI-V 直接接続時に使用）と併用

**改善**
- 送信後の TX→RX 切り替えを高速化（送信完了検出を高速化し、受信再開がより早く）

**Pi 連携**
- Pi API を v3.23 に更新。Admin → Update Pi の実行が必要（更新するまでバージョン不一致の警告が表示されます。更新時に Pi へ minimodem もインストールされます）

### v3.22（2026-10-15・build 62）

**FT8/FT4 デコード**
- CI-V ローカルの FT8/FT4 デコードを mfsk-core（Pi の高精度エンジン）に統一。大幅に高速化し、15 秒スロット内に確実に完了、弱信号デコードも改善（iOS でもネイティブ対応）

**バグ修正**
- 自局送信 FT8 メッセージの自動スクロールを修正
- MEMSET／スポットから設定した際、FT8 画面に入ると周波数が元に戻る不具合を修正

**安定化**
- SP2ALART やスポットからの周波数／モード／コールサイン／運用地（POTA/SOTA）の引き継ぎを安定化（モード設定のリトライを追加）

**Pi 連携**
- Pi API を v3.22 に更新。Update Pi が必要

### v3.21（2026-10-14・build 59）

**QSO ログ入力の改善**
- 交信相手の名前を記録する「QRA（名前）」欄を追加（ADIF の NAME として保存）
- 入力画面を閉じても内容を保持し、再度開くと復元（下書きホールド）。「クリア」ボタンで破棄可能
- スポットや SP2ALERT からコールサインを引き継ぐと下書きが上書きされる

**FT8**
- デコード行タップで QSO 開始画面が確実に開くように修正（「CQ POTA」を含む反応しないタップを解消）。正しい相手局を選択
- 周波数表示の操作を整理：タップでバンド周波数リスト、長押しでメモリ（両者の競合・メモリシートが即座に閉じる不具合を修正）

**FT8/FT4 ログ連携**
- 交信相手の POTA/SOTA と自局の運用地を記録
- FT8 の自動 QSO でも eQSL / Smart Ham Log 自動送信が動作
- Smart Ham Log の POTA/SOTA を正しいフィールド（SIG/SIG_INFO）に対応付け

**iCloud バックアップ**
- 設定と QSO ログを iCloud に自動バックアップ（再インストールしても復元可能・認証情報は含まれません）

### v3.20（2026-10-14・build 57）

**RTTY 受信の刷新**
- 受信復調を連続直交整合フィルタ＋サブサンプルタイミング復元に再設計。ノイズ・規定外ボーレート・端数サンプルレートに強く、より確実にデコード
- RTTY スペクトラム表示をマーク/スペース帯域に自動ズーム（信号が画面幅いっぱいに表示）

**運用地管理**
- JCC/JGC とメイデンヘッド・グリッドを GPS または地図から登録
- 現在地マップに POTA（緑）/SOTA（赤）ピンを表示（非アクティブな POTA 公園は非表示）
- UTC/ローカルの開始・終了時刻を持つ運用セッションに対応
- FT8 / RTTY / CW 送信画面に運用地セレクターバーを追加し、記録する各 QSO に運用地を自動反映

**QSO ログ拡張**
- QSL 方法（JARL/hQSL/No/Card/1-Way）、交信相手の GL/QTH、自局 GL、運用地（MY_CITY）の各項目を追加
- 入力フォームに UTC/ローカル時刻の切替を追加
- キャンセル/保存ボタンをダイアログのヘッダーに移動（キーボードで隠れないように）

**外部連携**
- My Call アカウントごとに eQSL へ自動アップロード（コメント→eQSL Remarks）
- Smart Ham Log（Cloudlog 互換ブリッジ）への QSO アップロードと接続テストに対応
- PSKReporter 受信レポート送信トグルを追加（FT8）
- QSO LIST に eQSL/SHL 送付状態を表示し、一括送付・公園/サミット単位の ADIF 一括エクスポートに対応

**接続画面**
- My Call 履歴のドロップダウンを追加

**iCloud バックアップ**
- 設定と QSO ログを iCloud Drive に自動バックアップ（バックグラウンド移行時に自動保存）。同じ iCloud アカウントで再インストールすると初回起動時に自動復元。接続画面から手動の保存/復元も可能（認証情報はキーチェーン管理のためバックアップには含まれません）

**バグ修正**
- FTX-1 内蔵 APRS ビーコンが開始しない問題を修正（BEACON TYPE が AUTO に切り替わらなかった不具合）

### v3.19（2026-10-10・build 54）

**バグ修正（Android v3.19 と共通）**
- CW キーヤーと受信音声を同時運用した際に送信 CW が最初や途中で途切れる「音切れ」を修正（CW キー信号を UDP で冗長送信）
- ファイアウォール（ufw）有効時に「ネットワーク検索」（Pi 自動発見）が効かない問題を修正（UDP 5001 を許可）

**新機能**
- リグ通信断の警告（rig_ok）: Pi が応答していてもリグ（rigctld 経由）と通信できていない場合に警告表示（`/radio/status` に `rig_ok` 判定を追加）

**Pi API 更新（v3.19）**
- API バージョンを 3.19 に更新（Android 埋め込み版・iOS 埋め込み版・FastAPI 配布版で統一）

### v3.18（2026-10-09・build 53）

**セキュリティ強化（Android v3.18 と共通）**
- WireGuard 設定に ufw ファイアウォール設定を統合（未設定の Pi でも自動導入・有効化）
- rigctld をループバック（127.0.0.1）限定に変更
- デバイスパス検証を追加（パストラバーサル対策）

**バグ修正**
- FT-991 / FT-991A の BK-IN が OFF にできない問題を修正（CAT コマンドを "BI" に修正）

**改善**
- WireGuard 設定ファイル名の初期値を WG_Raspi.conf に変更

**Pi API 更新（v3.18）**
- API バージョンを 3.18 に更新

### v3.17（2026-10-08）

**バグ修正（Android v3.17 と共通）**
- mfsk-decode ビルド失敗を修正（rustup toolchain install で解消）
- Setup Pi が GitHub の古いファイルをダウンロードしていた問題を修正
- FT8 デコードが api.py 再起動後に停止する問題を修正
- WireGuard Setup 改善（ufw トグル削除・固定 IP 視認性改善・トークン OCR スキャンボタン追加）

**Pi API 更新（v3.17）**
- API バージョンを 3.17 に更新

### v3.16（2026-10-07・build 48）

**新機能: Raspberry Pi ワンタップセットアップ（SETUP 画面）**
- 接続設定画面のメニューに「Pi Setup (SSH)」を追加
- Pi の IP アドレス・SSH ユーザー名・パスワードを入力してタップするだけで、クリーンインストール済みの Pi に FastAPI / Hamlib / Direwolf / mfsk-decode を一括インストール
- セットアップは SSH 経由で GitHub から最新スクリプトをダウンロードして実行（5〜10 分）
- セットアップ完了後に mfsk-decode のバックグラウンドビルドを自動トリガー

**Pi API**
- v3.15 から変更なし

### v3.15（2026-10-06・build 47）

**FT8 改善**
- SSE ストリーム切断中に qso_done を受信できなかった場合の QSO 状態リセットを自動化（ウォッチドッグ 60 秒タイムアウト）
- SSE 再接続を 1.5 秒に高速化
- 全デコードを ~/ALL.TXT に自動保存（WSJT-X 互換）
- LOG ボタン長押し → 最新 500 行の表示・共有・クリア

**RTTY 改善**
- PO/ALC メーター表示を追加
- 送信出力 +5%/-5% ボタンを追加（現在値表示）
- TX ゲイン範囲を 1〜100% に拡大
- RST ボタン拡張（519/529/539/549）
- CQ "73 DE [CALLSIGN] K" ボタンを追加
- 全送信テキストの先頭に "RTRT " を自動付加（RTTY 識別）
- CQ/ANS パネルにコール×1/×2/×3 リピートセレクターを追加

**About 画面**
- mfsk-core バージョン（v0.13.1）表示を追加

**Pi API 更新（v3.15）**
- mfsk-core v0.13.0 → v0.13.1 に更新
- /ft8/all_txt エンドポイント追加
- /admin/version に mfsk_version フィールドを追加

### v3.14（2026-10-06・build 46）

**RTTY 操作性改善**
- コマンドパネルを CQ / ANS タブ構成に刷新（Android と同一レイアウト）
- コマンドボタンを CW TX 画面と同じ配色に統一（送信マクロ: 紫、TX: 緑）
- 周波数表示タップ → 周波数直接入力、長押し → メモリ呼び出し
- RTTY 画面から QSO LOG 登録・一覧への遷移を追加
- TX ゲイン（音量）調整ボタンを追加（10–100%、5% 単位）
- FT-991A バンド別キャリア補正機能を追加

### v3.13（2026-10-04・build 45）

**修正**
- Pi API バージョン照合を "3.13" に修正
- Pi API 更新（v3.13）: FT8 デコード深さ改善、mfsk-core v0.13.0、BrokenPipeError 対処

### v3.12（2026-10-03・build 40）
**新機能**
- RTTY 送受信画面を追加（メイン画面の RTTY ボタン。Android 版 v3.10 の RTTY と同等）
  - 受信: ソフトウェア AFSK モデム（Goertzel 法 2125/2295 Hz 復調・ITA2 デコード）、
    スペクトラム表示とオートチューン
  - 送信: Pi 経由の AFSK 音声送信（`RttyPiAudioTx.swift`）。ダイヤルオフセットを自動補正
    （Mark トーン分と FT-991A の DATA SHIFT 1000 Hz 分）
  - CI-V 直接接続時は RTTY を使用できません（送受信とも Pi の音声経路に依存するため）

**修正・改善**
- 接続の安定性: ポーリング失敗で即切断していたのをやめ、8 秒間は「再接続中」表示のまま
  セッションを維持。Pi 復帰後は自動でリグを再オープン
- Pi の FastAPI 再起動後に周波数 0 のまま固まる状態を検出し、自動でリグを再オープン
- 音声: AVAudioSession の操作をメインスレッド外で実行し、音声再開時のアプリ凍結を解消
- CI-V 音声エンジンの自動復旧（PTT 後に `play()` でクラッシュする問題を修正）
- PTT 音声送信の入力タップ残留によるクラッシュを修正
- iOS 26 で `.local` 名が解決できず受信音声が無音になる問題を修正（解決済み IP を使用）
- Admin「Update Pi」: 完了マーカーを `create_api.sh` の出力（`=== DONE ===`）に合わせ、
  Android と同じ 2 ステップ手順に統一（api.py の再送を廃止・待機時間を 8 分に延長）

**Pi API 更新（v3.12）**
- Admin →「Update Pi」で Raspberry Pi 側を更新してください
- リグ選択・音声デバイス選択をファイルに保存し、FastAPI 再起動後も自動復旧経路を維持
- 受信音声チェーンのゲインを +20 dB → +6 dB に変更（クリッピング解消・RTTY デコード改善）
- 既に同じレートで配信中の場合は再接続時に FT8 キャプチャを止めない（音切れ解消）
- 診断用エンドポイント `/admin/amixer` を追加（`/radio/rtty_fsk_tx` は実験的エンドポイントで、アプリからは未使用）
- mfsk-decode を mfsk-core v0.12.0 に更新

### v3.11（2026-09-28）
- Android v3.11 に合わせたバージョン統一リリース（Pi API 3.10）

### v3.10（2026-09-23）
- MEM SET / SP2ALERT から FT8/FT4 画面へ遷移する際、FT8/FT4 モードを正しく設定
- MEM SET シートを閉じた直後に FT8 バンドダイアログが表示されない問題を修正
- Pi API 3.10（FT4 TX 周期検出改善、Direwolf / aplay クラッシュ対応）

### v3.05（2026-09-20）
- Android v3.05 に合わせたバージョン番号の統一
- api.py v3.04 同梱（PTT Broken Pipe 修正済み）

### v3.04
**修正**
- SOTA スポット画面で同一局・同一サミットの重複エントリが表示される問題を修正（最新スポットのみ表示）
- PTT 音声送信（TX）中に発生していた Broken Pipe エラーを修正（api.py OSError キャッチ）

**Pi API 更新（v3.02 → v3.04）**
- Admin →「Update Pi」で Raspberry Pi 側を更新してください

### v3.01
**新機能**
- FT8 / FT4 ローカルデコード対応（CI-V モード）
  - ft8lib（C ライブラリ）を Objective-C ブリッジ経由で使用
  - CI-V 接続時、Pi 不要で iPhone 上でオンデバイスデコード
- POTA ハンターログ取得画面（pota.app 連携）
- POTA / SOTA スポット呼び出し機能（メモリダイアログ）

### v3.00
**変更（破壊的）**
- FT8/FT4 をサーバーサイドデコード（Pi 上の `jt9`）に移行
  - WebFT8（WebView + WASM）を廃止
  - WebFT8 HTTPS サーバー（ポート 8443）を廃止

**新機能**
- USB-NCM CWキーヤー中継（`UsbRelayService.swift`）
  - AtomS3 Lite Client を iPhone に USB-NCM で接続し、CW 信号を Pi ブリッジへ中継
- FT8 デコード結果を SSE でリアルタイム配信（`/ft8/rx_msgs`）
- ネットワーク自動検索ボタン（接続設定画面）

---

## ライセンス

使用ライブラリのライセンスは [LICENSES.md](LICENSES.md) を参照。
