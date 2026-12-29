# Wifi RIG CTRL for Android — v5.021

Android スマートフォンからアマチュア無線機をWi-Fi経由でリモート操作するコントローラーアプリ。

> **English summary** — Wifi RIG CTRL is an Android controller app for amateur (ham) radio operators. It connects to a transceiver over Wi-Fi via a Raspberry Pi (Hamlib/FastAPI) or directly to an IC-705 / IC-9700 (CI-V). Features: RX audio, PTT/mic TX, CW decode & send, USB/BLE CW keyer, FT8/FT4 server-side decode via jt9, APRS beacon, RTTY AFSK TX/RX, QSO log, Raspberry Pi SSH one-tap setup, Picture-in-Picture, multiple profiles.

---

## 動作要件

本アプリ単体では動作しません。次のいずれかのハードウェアが必要です。

| 接続方式 | 必要なもの |
|---|---|
| **Raspberry Pi 経由** | Raspberry Pi Zero 2W 以上のスペック（Hamlib + FastAPI サーバー導入済み）＋ 対応無線機<br>※ FT8デコードには Raspberry Pi 4 以上推奨（Pi 5 1GB も可） |
| **直接CI-V接続** | Icom IC-705 または IC-9700（Android と同一Wi-Fiネットワーク） |

- Android 7.0 (API 24) 以上
- Wi-Fi接続必須

---

## 接続方式別 星取表

| 機能 | Raspberry Pi 経由 | CI-V Wi-Fi直接 | CI-V Bluetooth ※1 |
|---|:---:|:---:|:---:|
| 周波数表示・変更 | ○ | ○ | ○ |
| モード表示・変更 | ○ | ○ | ○ |
| フィルタ幅変更 | ○ | ○ | ○ |
| Sメーター表示 | ○ | ○ | ○ |
| 送信出力（RF Power）変更 | ○ | ○ | ○ |
| スケルチ変更 | ○ | ○ | ○ |
| ブレークイン（BK-IN）ON/OFF | ○ | ○ | ○ |
| PTT ON/OFF | ○ | ○ | ○ |
| マイク音声 TX（PTT中ストリーミング） | ○ | ○ | ○ |
| 受信音声 RX（スピーカー再生） | ○ | ○ | ○ |
| CW テキスト送信 | ○ | ○ | ○ |
| CW デコード（受信音声） | ○ | ○ | ○ |
| USB CWキーヤー（F2A Keyer Link／DualKey 等） | ○ | △ ※3 | × |
| BLE CWキーヤー（DualKey-BLE 等） | ○ | △ ※3 | × |
| CQ リピート | ○ | × | × |
| ノイズリダクション（NR） | ○ | × | × |
| Wi-Fi PTT（M5Atom 等外部デバイス） | ○ | × | × |
| FT8 / FT4（サーバーサイドデコード） | ○ | × | × |
| FT8 / FT4（ローカルデコード ※2） | × | ○ | ○ |
| APRS ビーコン送信 | ○ | ○ | △ ※4 |
| バンドスコープ（② CATスイープ） | ○ | × | × |
| バンドスコープ（① ネイティブ・受信音両立） | × | ○ ※Icom | × |

○: 対応　△: 条件つきで対応　×: 非対応

**※1** CI-V Bluetooth：IC-705 等を Bluetooth RFCOMM（SPP）で接続。音声は Bluetooth SCO 経由。  
**※2** ローカル FT8 は、JL1NIE 局の mfsk-core（GPL-3.0）を jl1nie.github.io から実行時に非表示 WebView へ読み込んでデコード（アプリ非同梱・SHA-256 照合・キャッシュなし）。読み込めない場合（圏外・FT4 など）は同梱の ft8_lib（MIT, JNI）でデコード。送信は ft8_lib。Wi-Fi CI-V は RS-BA1 音声ストリームを入力、Bluetooth CI-V は BT SCO 音声を入力。  
**※3** CI-V 直結での打鍵：CW は Wi-Fi モードの Wifi_Rig_CW Server へ送ります（v5.02。実機では未確認）。FM・D-STAR はアプリが作る 700Hz のトーン（F2A）で送ります。  
**※4** RS-BA1 の音声を併用するか、スマホの音声出力をリグの MIC につなぐ場合。

---

## 主な機能

### 基本制御
- 受信周波数・モード・Sメーターのリアルタイム表示（200ms ポーリング）
- 周波数変更（ステップ: 1Hz / 10Hz / 100Hz / 500Hz / 1kHz / 5kHz / 10kHz / 20kHz）
- モード・送信出力・スケルチ・フィルタ幅の変更（◀▶ ボタンで ±1% / ±100Hz 調整）
- ノイズリダクション（レベル 0〜5、SQL ボタン長押しで循環）

### 音声
- 受信音声のスピーカー再生（サンプリングレート選択可: 8k〜48kHz）
- PTT ON/OFF ＋ マイク音声のリアルタイム送信
- Wi-Fi PTT（M5Atom 等の外部デバイス経由）

### CW
- CW デコード（受信音声から最大5局同時・リアルタイム表示）
- **CW ニューラル補完（DeepCW）**：DSP の読みをすぐ表示し、数秒後に DeepCW（端末内のニューラルモデル）の読みで置き換え。自信の低い文字は灰色
- CW 送信（テキスト入力、WPM 調整、プリセットメッセージ）
- CQ リピート（回数・インターバル設定）
- ローカルサイドトーン再生（低レイテンシ、200ms バッファ）
- **USB CWキーヤー対応**（M5ATOM Lite / M5ATOM S3 Lite を OTG USB で直結）
- **BLE CWキーヤー対応**（DualKey-BLE / RemoteKeyer-BLE）
- FM-CW モード（FM時はPTT per element + PCMトーンストリーミング）

### FT8 / FT4
- **サーバーサイドデコード（Raspberry Pi モード）**: Pi 上の `mfsk-decode`（mfsk-core v0.18.0、Pi 上で GitHub から取得してビルド）が15秒ごとに音声をデコード
- **SSE（Server-Sent Events）**: デコード結果をリアルタイムで Android に配信
- **ローカルデコード（CI-V モード）**: mfsk-core（実行時読み込み・WebView 内で実行）による端末上のデコード。読み込めない時は ft8_lib（JNI）にフォールバック（Pi 不要）
  - Wi-Fi CI-V: RS-BA1 音声ストリーム（8kHz）を入力
  - Bluetooth CI-V: Bluetooth SCO 音声（12kHz）を入力
- **ウォーターフォール表示**: FT8 画面にリアルタイムスペクトル表示
- **ネイティブ RecyclerView UI**: WebView 不使用、軽量・高速
- FT8 メッセージタップで TX 欄に自動入力（CQ→応答、+レポート→RR73、RR73→73）
- CQ のみ表示フィルター、QSO ログ（ADIF エクスポート対応）
- TX前後の周波数・モード自動保存・復元

### RTTY
- RTTY AFSK 送受信（Pi 経由。2125/2295 Hz Goertzel 復調・ITA2 デコード）
- スペクトラム表示・ヒステリシス付きオートチューン・FIX モード
- コマンドボタン（CQ/ANS タブ切替）・TX テキスト入力・ゲイン調整
- FT-991A バンド別キャリア周波数補正（HF / 50 / 144 / 430 MHz）
- CI-V 直接接続時は使用不可（Pi の音声経路に依存）

### APRS
- APRSビーコン送信（GPS対応・手動座標入力も可）
- コールサイン・SSID・パス・シンボル・コメント設定
- 送信間隔・ボーレート（1200 / 9600）設定
- **APRS受信局リスト**: Pi が受信した APRS ステーションの一覧・距離・方位コンパス表示

### バンドスコープ
**Sメーター長押し**でバンドスコープ画面を起動。接続方式により2方式を自動で切替。

- **① ネイティブスコープ（CI-V 直接接続・IC-705 / IC-9700 等の Icom 機）**
  - リグ内蔵 DSP スペクトラムを **CI-V コマンド `27 00`** で受信して表示
  - **VFO を動かさないので受信音を流したまま連続表示**（START / STOP）
  - SPAN はリグ対応の 5k〜500kHz（Center モード）
- **② CATスイープ（Raspberry Pi モード・FTX-1 等すべての機種）**
  - Hamlib 経由で VFO を STEP 刻みで掃引し、各点の S メーター（`l STRENGTH`）を読み取って描画
  - **SCAN**: 1 回だけ掃引（連続掃引しないため普段は SPK オンのまま通常受信が可能。掃引の一瞬だけ受信音が乱れる）
  - SPAN は 10kHz〜40MHz。分解能はメイン画面の STEP 設定に追従。送信中は掃引しない
- 共通: **タップで即 QSY**、**POTA / SOTA スポットのオーバーレイ**（表示 ON/OFF・プログラム／アソシエーションでフィルタ可能）、SPAN はバンドごとに記憶
- ※ Yaesu（FTX-1 等）は CAT でスコープ波形を出力できないため ① 非対応。CI-V Bluetooth・Demo も非対応

### 接続
- 複数プロファイル対応（接続先ごとに保存・切替）
- API キー認証
- mDNS（.local ホスト名）対応
- WireGuard VPN 経由のリモートアクセス対応
- **CI-V Bluetooth 接続**: IC-705 等へ Bluetooth RFCOMM（SPP）で直接接続
  - 音声は Bluetooth SCO（BT ヘッドセットプロファイル）経由
  - Wi-Fi が利用できない環境でもリグ制御が可能

### POTA / SOTA 連携
- **メモリ/スポットダイアログ**: プリセット周波数・ユーザーメモリ・POTAスポット・SOTAスポットをタブ切替で呼び出し
- **SP2ALERT 連携・URL スキーム**: POTA/SOTA スポット通知アプリや他のアプリ・ブラウザから `wifirigctrl://setfreq`（またはブロードキャスト）で周波数・モード・相手のコール/番号を受け取り自動設定（仕様は `URL_SCHEME.md`）
- **POTA ハンターログ取得**: pota.app へのログインを仲介し、ハンターのアクティベーション履歴を取得

### その他
- ピクチャー・イン・ピクチャー（PiP）対応（TX中・CW打鍵中にホームボタンで小画面移行）
- **アプリ内ヘルプ**: 日本語・英語対応の操作ガイド画面
- 管理画面（Piサーバーファームウェア・CWブリッジ・Hamlib のアップデート、ビルドログ確認）
- About画面で Pi API バージョン・Hamlib バージョン・FT8デコード状態確認

---

## Wifi_Rig_CW との関係

**Wifi_Rig_CW** は、M5Stack デバイスに書き込む CW キーヤーのファームウェアプロジェクトです。  
本アプリはこのファームウェアが動作するデバイスと **USB（CDC）または Bluetooth LE** で接続し、CW キー信号を中継します。

### 対応デバイスとファームウェア

| デバイス名 | ハードウェア | 接続方式 | ファームウェア |
|---|---|---|---|
| **DualKey** | M5AtomS3 (AtomS3) | USB CDC（OTGケーブル） | Wifi_Rig_CW_DUALKEY v1.43 |
| **DualKey-BLE** | M5AtomS3 (AtomS3) | Bluetooth LE | Wifi_Rig_CW_DUALKEY v1.43 |
| **RemoteKeyer-BLE** | M5StackCore 等 | Bluetooth LE | Remotekeyer_M5Stack_Server v1.43 |
| **Wifi_Rig_CW Ver1.44** | ATOM S3 Lite／Chain DualKey | USB MIDI | Ver1.44（v5.02 以降のアプリで使用。BLE は非対応） |

### 動作の流れ

```
パドル / 電鍵
      │
      ▼
DualKey / DualKey-BLE / RemoteKeyer-BLE (M5Stack)
      │  USB CDC（OTGケーブル） or Bluetooth LE (Nordic UART Service)
      ▼
Wifi RIG CTRL (Android)   ←── 本アプリ
      │  UDP (ポート 8889)
      ▼
Raspberry Pi (cw_bridge.py)
      │  CAT / シリアル
      ▼
無線機
```

---

## プロジェクト構成

```
Wifi_RIG_CTRL_ForAndroid_5.021/
├── app/src/main/
│   ├── java/com/example/wifi_rig_ctrl/
│   │   ├── MainActivity.kt              # メインActivity・PiP制御
│   │   ├── SplashFragment.kt            # 起動画面
│   │   ├── ConnectFragment.kt           # 接続設定画面
│   │   ├── RigSelectFragment.kt         # リグ選択画面
│   │   ├── MainControlFragment.kt       # メインコントロール画面
│   │   ├── Ft8Fragment.kt               # FT8/FT4画面（ネイティブUI + ウォーターフォール）
│   │   ├── WaterfallView.kt             # FT8リアルタイムウォーターフォール
│   │   ├── AprsSettingsFragment.kt      # APRS設定画面
│   │   ├── AprsReceivedFragment.kt      # APRS受信局リスト（距離・方位表示）
│   │   ├── CompassView.kt               # 方位コンパスView（APRS受信画面用）
│   │   ├── PttSettingsFragment.kt       # PTT設定画面
│   │   ├── FreqInputFragment.kt         # 周波数入力ダイアログ
│   │   ├── MemoryDialogFragment.kt      # メモリ/POTAスポット/SOTAスポット呼び出しダイアログ
│   │   ├── HelpActivity.kt              # アプリ内ヘルプ（日英切替）
│   │   ├── PotaHuntLogActivity.kt       # POTAハンターログ取得（pota.app連携）
│   │   ├── Sp2alertReceiver.kt          # SP2ALERT連携 BroadcastReceiver
│   │   ├── UpdateFragment.kt            # 管理・アップデート画面
│   │   ├── AboutFragment.kt             # バージョン情報
│   │   ├── data/
│   │   │   ├── RigApiService.kt         # Hamlib HTTP API クライアント
│   │   │   ├── CivTcpService.kt         # CI-V Wi-Fi (RS-BA1互換) 直接接続
│   │   │   ├── CivBtService.kt          # CI-V Bluetooth (RFCOMM SPP)
│   │   │   ├── CivBtAudio.kt            # Bluetooth SCO 受信音声ループバック
│   │   │   ├── AudioStreamService.kt    # 受信音声ストリーム（Pi モード）
│   │   │   ├── AudioTxService.kt        # 送信音声ストリーム
│   │   │   ├── UdpPttService.kt         # Wi-Fi UDP PTT
│   │   │   ├── CwUsbService.kt          # USB CWキーヤー (CDC)
│   │   │   ├── CwBleService.kt          # BLE CWキーヤー (Nordic UART)
│   │   │   ├── CwDecoder.kt             # 受信音声→モールス符号デコーダ
│   │   │   ├── CwKeyDecoder.kt          # キー状態→文字デコーダ
│   │   │   ├── Ft8Jni.kt               # FT8 JNIブリッジ（libft8jni.so）
│   │   │   ├── Ft8LocalEngine.kt        # FT8ローカルエンジン（CI-Vモード用）
│   │   │   ├── HunterStore.kt           # POTAハンターデータ永続化
│   │   │   ├── NtpClient.kt             # NTP時刻同期
│   │   │   ├── ProfileConfig.kt         # プロファイル定義・永続化
│   │   │   ├── AppPrefs.kt              # SharedPreferences ラッパー
│   │   │   └── Models.kt                # データモデル・定数
│   │   └── viewmodel/
│   │       └── MainViewModel.kt         # メインViewModel（全状態管理）
│   ├── assets/
│   │   ├── api.py                       # FastAPI サーバー（Pi に送信）
│   │   ├── create_api.sh                # Pi 環境セットアップスクリプト
│   │   ├── cw_bridge.py                 # CW ブリッジスクリプト
│   │   ├── help.html                    # ヘルプページ（英語）
│   │   ├── help_ja.html                 # ヘルプページ（日本語）
│   │   └── install_hamlib.sh            # Hamlib ビルドスクリプト
│   ├── jni/                             # ft8_lib NDK ビルド設定（ft8jni ネイティブライブラリ）
│   └── res/layout/
│       ├── fragment_ft8.xml             # FT8 ネイティブレイアウト
│       ├── item_ft8_msg.xml             # RecyclerView 行レイアウト
│       └── ...
└── README.md
```

---

## 接続フロー

```
Android
  │
  ├─[Raspberry Pi モード]── HTTP ──► Raspberry Pi
  │                                      │
  │                                 Hamlib/rigctld
  │                                 FastAPI v5.02
  │                                      │
  │                                 mfsk-decode (mfsk-core)  ← 15秒ごとにデコード
  │                                      │
  │                                   無線機 (CAT)
  │
  │    FT8デコード結果 ──SSE──►  Android (RecyclerView)
  │
  ├─[CI-V 直接モード]── TCP (RS-BA1互換) ──► IC-705 / IC-9700
  │                          Port 50001
  │
  ├─[USB CWキーヤー]── USB CDC (OTGケーブル) ──► DualKey (M5AtomS3)
  │
  └─[BLE CWキーヤー]── Bluetooth LE (Nordic UART) ──► DualKey-BLE / RemoteKeyer-BLE
```

---

## インストール

### Android アプリ

```bash
export JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
./gradlew assembleRelease
```

署名済み APK: `app/build/outputs/apk/release/app-release.apk`

> **公開ソースからビルドする場合** — 署名鍵（`wifi_rig_ctrl.jks`）と `local.properties` は公開していません。
> `./gradlew assembleDebug` は鍵なしでビルドできます（既定のデバッグ鍵で署名）。リリースビルドには自分の鍵を用意し、
> `local.properties` に `STORE_PASSWORD` / `KEY_ALIAS` / `KEY_PASSWORD` を設定してください。
> ビルド出力先は `app/build.gradle` の `layout.buildDirectory`（`/private/tmp/wifi_rig_ctrl_build_502`）です。

利用するだけなら Google Play からインストールしてください：https://play.google.com/store/apps/details?id=com.ji1ore.wifi_rig_ctrl
APK から入れる場合：
1. `Wifi_RIG_CTRL_v5.021.apk`（約 60MB。DeepCW を同梱）を Android デバイスに転送
2. Android の設定から「提供元不明のアプリ」を許可
3. APK をタップしてインストール

### Raspberry Pi サーバー

#### 新規セットアップ（SETUP 画面を使用）

> **前提**: Raspberry Pi に Raspberry Pi OS がクリーンインストールされていること。Pi がスマートフォンと同じ Wi-Fi ネットワークに参加しており、SSH が有効であること。

1. アプリを起動し、接続設定画面（CONNECT 画面）を開く
2. **「SETUP Pi」ボタン**をタップ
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

#### 既存環境のアップグレード

アプリ内の Admin 画面（接続設定画面のメニュー → Admin）→「Update Pi」ボタンをタップ。
最新の `api.py` と `create_api.sh` が Pi に送信され、FastAPI が再起動します。

```bash
# 手動で更新する場合（Pi 上で実行）
sudo systemctl restart fastapi
```

---

## 通信ポート一覧

| 用途 | プロトコル | デフォルトポート |
|---|---|---|
| Hamlib FastAPI | HTTP | 8000 |
| 受信音声ストリーム | HTTP (chunked) | 50000 |
| Wi-Fi PTT (M5Atom) | UDP | 8888 |
| CW Bridge (USB/BLE中継) | UDP | 8889 |
| CI-V 制御 (IC-705) | TCP | 50001 |

> **v3.00 変更点**: WebFT8 HTTPS サーバー（ポート 8443）を廃止。FT8デコード結果は FastAPI（ポート 8000）の SSE エンドポイント `/ft8/rx_msgs` で配信。

---

## FastAPI FT8 エンドポイント

| エンドポイント | メソッド | 説明 |
|---|---|---|
| `/ft8/start` | POST | FT8 デコードループ開始 |
| `/ft8/stop` | POST | FT8 デコードループ停止 |
| `/ft8/rx_msgs` | GET (SSE) | デコード結果ストリーム（keepalive 20秒） |
| `/radio/status` | GET | `ft8_decode_running` フラグを含むステータス |

SSE メッセージ形式:
```json
{
  "type": "decode",
  "period": 42,
  "utc_sec": 630,
  "msgs": [
    {"freq": 1234, "snr": -10, "dt": 0.3, "msg": "CQ JA1ABC PM85"}
  ]
}
```

---

## Raspberry Pi セットアップ

### クリーンインストール後の初回セットアップ

> Raspberry Pi OS を新規インストールした直後の状態を前提とします。

**接続設定画面 →「SETUP Pi」ボタン** から SETUP 画面を開き、Pi の IP アドレス・SSH ユーザー名・パスワードを入力して「Run Setup」を実行してください。詳細な手順は [インストール → 新規セットアップ](#新規セットアップsetup-画面を使用) を参照。

### 既存環境のアップグレード

| アップグレード元 | 方法 |
|---|---|
| v3.00 以降 | Admin 画面の「Update Pi」ボタンで自動更新 |
| v2.02 以前 | SETUP 画面から再セットアップを推奨 |

---

## プライバシー

- 広告・使用状況のトラッキング: **なし**
- 開発者のサーバーへのデータ送信: **なし**。POTA・SOTA・eQSL などの外部サービスとは、利用者がその機能を使ったときだけ通信します（詳しくは `PRIVACY_POLICY_iOS.md`。Android・iOS 共通）
- 位置情報: APRSビーコン送信時・FT8グリッドロケーター取得時のみ使用（ユーザーが明示的に許可した場合）
- マイク: PTT送信中にのみ使用（録音・保存なし）

---

## バージョン履歴

### v5.021（2026-12-30・versionCode 188）
- F2A Keyer Link：USB でつなぐと、「開くアプリ」の候補に Wifi_Rig_CTRL も出るようにしました。選ぶとアプリが開き、Link につながります
- F2A Keyer Link：見分け方を USB の番号から製品名に変えました。Link の新しいファーム Ver1.09 をつないでも「unsupported」と表示されません。以前のファームもそのまま使えます
- RIG CONNECT 画面の「終了」ボタンを右上に移しました。画面をスクロールしても押せます
- Pi API は 5.02、M5 ファームウェアは 4.21 のままです。v5.02 で Update Pi を済ませていれば、もう一度行う必要はありません

### v5.02（2026-12-29・versionCode 187）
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
**不具合の修正**
- CI-V（Wi-Fi）：アプリを強制終了した後などに、再接続できないことがあった問題を修正
- Pi 経由：ダイアログを閉じるたびに CW の中継を起動し直し、しばらく打鍵が届かなくなることがあった問題を修正
**Pi・M5**
- Pi API を 5.02 に更新（アプリ更新後に Admin → Update Pi が必要）。Update Hamlib は不要です（v5.00 で IC-7110 用に実行していない場合を除く）。mfsk-core は 0.18.0、M5 ファームウェアは 4.21 のまま
- Update Pi で、CW の打鍵を中継するプログラム（cw_bridge.py）も更新するようにしました

### v5.00（2026-12-29・versionCode 182）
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
- Pi 経由の受信音：スマホ回線や VPN で通信が揺らいだときの途切れを減らしました（約 0.6 秒ためて再生し、途切れたときは最大約 1.5 秒まで自動で増やします）
- 受信音が急に大きくなったとき、再生する音だけを一定の大きさに抑えるようにしました（普段の大きさの音とデコードには影響しません）
- PTT を離した直後に、話し終わりが切れることがあった問題を修正（Pi が最後まで再生してから送信を止めます。離してから送信が止まるまで 0.5〜1 秒ほどかかります）
- アンテナチューナーが使えないとき（つながっていない場合など）は、TUNER の表示を OFF に戻して知らせます
- CI-V 直結（Icom）で、FM レピーターのシフト方向と CW の送信周波数のずらしが正しく設定されない問題を修正
- RIG CONNECT 画面の選択リストで、アプリが落ちることがあった問題を修正

**VPN（WireGuard）**
- VPN の接続中に、約2分おきに 10〜15 秒ほど音や操作が止まることがある問題への対策：これから作る VPN 設定に PersistentKeepalive を入れないようにしました
- 既に VPN を設定済みの方は、WireGuard アプリのトンネルの編集で「持続的キープアライブ」の 25 を消して空欄にし、WireGuard を強制停止してから ON にし直してください（VPN の作り直しは不要）

**Pi・M5**
- Pi API を 5.00 に更新（アプリ更新後に Admin → Update Pi が必要）。mfsk-core は 0.18.0、M5 ファームウェアは 4.21 のまま
- 同じリグにつなぎ直したとき（2台目の端末からつないだときなど）、モード一覧から D-STAR や C4FM が消えることがあった問題を修正

### v4.50（2026-12-23・versionCode 181）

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
- CI-V（Wi-Fi／Bluetooth）で CW デコードを始めると、SPK が ON 表示なのに受信音が出なかった問題を修正
- Pi 接続で、CW デコード中に受信音が数秒途切れることがあった問題を改善（再生の余裕を増やし、デコーダへの受け渡しを再生と別の処理にした。受信音の遅れは約 0.15 秒増えます）
- CW デコードの停止・再開やモード切り替えのときに、アプリが落ちることがあった問題を修正（DeepCW・スキマーのモデルを推論中に閉じていた）
- CW スキマーの行を長押しで、その局のコールを DX 欄に入れる／AUTO HUNT を始める
- CW スキマー：受信中の局が送信をやめると、まだ確定していない最後の文字を薄紫で先に表示（DistillCW 0.4 の先出し。表示だけで、自動応答の判断には使いません）
- Pi API は 4.25 のまま（Update Pi は不要）。mfsk-core は 0.18.0、M5 ファームウェアは 4.21 のまま

### v4.25（2026-12-21・versionCode 179）

- CW 送信画面に AUTO RUN／AUTO HUNT／自動停止／文面 を追加。受信デコードの結果を使って簡単な交信に自動で応答します
- RUN：CQ を出し、呼んできた局にレポート（相手のコール UR 599 … BK）を送り、相手の確認（R TU／599）で「TU 自局コール」を送ってログに残します。相手の「TU TU 73 EE」を聞いたらすぐ次の CQ
- HUNT：DX 欄の局（空なら CQ を出している局）が受付状態になったら「自局コール K」で呼び、レポート交換のあと「TU 73」で締めます
- 確信の持てないコールは部分コール＋? や QRZ? で聞き返します。DeepCW の読みも判定に使います
- 聞き返しを経た交信は「要確認」としてログに残し、eQSL／Smart HAMLOG へは自動送信しません
- 運用者が見ている前提の機能です。操作が10分ないと止まり、自動で10交信続くと確認待ちになります。状態欄の長押しで判定記録を表示
- DX ボタン：UR 599 の前に相手のコールを入れます（CQ／ANS 共通。自動応答のレポートにも反映）
- デコード欄の水色コールを長押しで DX 欄に入れられます
- CW スキマー：S メーターのタップで、帯域内の複数の CW 局を同時にデコード。行をタップするとその局に周波数を合わせて戻ります
- CW の後段補正が、別の正しいコールを自局コールに書き換えないようにしました
- コメントに QRT（運用終了）とあるスポットに赤い QRT マークを付けて薄く表示（POTA／SOTA 一覧・バンドスコープ・FT8 のスポット情報）
- Pi 経由：自局の送信が周期の境界をまたぐと相手の返信周期を捨てていたため、同じ文を送り続けて次に進まないことがありました。録音を続けて返信を復号し、遅れて始まった送信は周期内に収まるよう頭を詰めます
- CI-V 直結：交信中は速い復号（ft8_lib）で次の送信文を決めます
- 送信が止まらない（PTT が切れない）ことがあった問題を修正（PTT OFF の順序と送り直し、文字送信の停止時に PTT OFF）
- Pi API を 4.25 に更新（アプリ更新後に Admin → Update Pi が必要）。mfsk-core は 0.18.0 のまま。M5 ファームウェアは 4.21 のまま

### v4.24（2026-12-14・versionCode 178）

- **CW のニューラル補完（DeepCW）の確定を早くした。** DeepCW が読み直す範囲を 12 秒 → 8 秒、読み直す間隔を 1 秒 → 0.5 秒にし、窓の終わりの 1 秒前で確定する。DSP より約 1〜2 秒遅れで確定する（約 1.5 秒早い）。録音・合成信号 7 種類（オンエア強・パイルアップ・W1AW −9dB／フェージング・ICOM 実録・JR9HET/9 実録・QSO 合成 −9dB）の評価で平均 77.2% → 78.2%。Android は ONNX Runtime で、デコード開始から約 1 秒後に DeepCW の読みが出始める（変更なし）。
- **FT8：mfsk-core 0.18.0。** CI-V 直結時に使う mfsk-core（JL1NIE局、Web 部品）を 0.18.0 のスナップショット `v1-69736292f67c3fad` に更新し、読み込み前の SHA-256 照合の値も更新（変わったのは `ft8_web.js` と `ft8_web_bg.wasm`）。Pi 側の mfsk-core も 0.18.0 に更新。
- About の Pi 情報に、実際にビルドできた mfsk-core の版を表示（未ビルドは `not built`）。これまでは api.py に書いた版を出していたため、ビルド失敗でも新しい版に見えていた。
- **Pi API を 4.24 に更新（Admin → Update Pi が必要。FT8 デコーダの再ビルドに 15〜30 分）。** M5 は v4.21 のまま。

### v4.23（2026-12-11・versionCode 177）

- **CW 受信デコードにニューラル補完（DeepCW）を追加。** 公開モデル DeepCW（e04/deepcw-engine、MIT）を同梱し、端末内だけで動かす。表示は 2 段で、上の段は DSP の読みを下線付きですぐに出し、DeepCW が同じ音声を 12 秒の範囲で読み直した結果で置き換える。下の段（緑）は DSP の読みと dit/dah 符号。灰色＝自信が低い読み、水色＝スポット・ログの候補で音声でも確認できたもの、琥珀色＝候補に読み替えた語。単語の区切りも QSO の語・コールサイン・番号に合わせて切り直す。Android は ONNX Runtime で動かし、デコード開始から約 1 秒後に DeepCW の読みが出始める。
- **DSP デコードの改善。** 文字の先頭の短点を雑音として捨てる誤り（J→O、1→MM、R→N）と、無信号のあとで先頭の要素が引き伸ばされたときの読み違い（J→B／MM）を減らした。弱い信号の単語を辞書の語に置き換える処理（オレンジ表示）は止めた。
- **メイン画面に選択中の相手**（コールサイン・POTA/SOTA 番号・公園/山岳名）を表示。クリアボタンでメイン・CW TX・RTTY の相手とログのプリフィルをまとめて消せる。
- **Smart HAMLOG 連携**：送信成功の判定を 2xx かつ `status: created` に、ADIF に `STATION_CALLSIGN` を追加、接続テストで理由（キー・アドレス・回数上限・通信不可）を出し分け、まとめて送るときは 0.6 秒間隔・429 は `Retry-After`（ないときは 60 秒）待って再送、表記を「Smart HAMLOG」「Cloudlog 互換の受け口」にそろえた。
- **URL スキーム `wifirigctrl://setfreq` に対応**（ブラウザからも呼べる。仕様は GitHub の `URL_SCHEME.md`）。動きは iOS と同じ：コール・POTA・SOTA は周波数がなくても入る／モードが空なら USB・LSB／リグ未接続なら接続時に合わせる／FT8・FT4 は FT8 画面を開く。SP2ALERT 向けの従来のブロードキャストも同じ動きにそろえた。
- MEMSET でモードを変えたあとや周波数入力の画面から戻ったあとに、上段のモードボタンが細くなり文字が縦に並ぶことがある問題を修正。
- Pi API は 4.22 のまま（Update Pi 不要）。M5 は v4.21 のまま。

### v4.22（2026-12-03・versionCode 176）

- **Pi に接続できなくなる問題を修正（Pi 側）。** RTTY 受信の切断・再接続を繰り返すと、Pi の音声配信スレッドが自分自身とロック待ちで止まり（GC で同じスレッド上にジェネレータの後始末が走り、同じロックを二重に取りに行く）、同期 API 用のスレッドプール（40 本）が使い切られて `/rigs` を含む接続が 10 秒でタイムアウトしていた。ロックを再入可能にし、ロック保持中のキュー操作をやめ、購読のロック待ちに 3 秒の上限を設けた。
- RTTY 受信のサーバー側待ち受けに 1 秒タイムアウトを追加。Pi のスレッドプール上限を 40 → 100 に拡大。
- **Pi API を 4.22 に更新（Admin → Update Pi が必要）。** アプリ側の変更は期待 API バージョンと表示バージョンの更新のみ。

### v4.21（2026-12-02・versionCode 175）

- **周波数表示**：大きい周波数の左上に選択中のVFO（A / B / Main / Sub）、右下に反対側の周波数・モードを小さく表示（Pi 経由は Pi API 4.21 が必要。Main/Sub 機は2波表示のときのみ。CI-V 直結は Icom の CI-V コマンドで反対側を読む）。
- マクロパッド：「Macro Pad Keys」画面で、ショートカットキーを使うかどうか(オフにするとパッドは通常のキーボードとして動く)と、効く画面(メイン画面のみ／すべての画面)を選べるようにしました。すべての画面にした場合、メイン画面以外ではノブ=周波数のUP/DOWN、モード・SPK・VFOのキーが使えます(PTTと項目の選択はメイン画面のみ、文字入力中は無効)。
- アプリの表示言語を Pi に伝え、Pi から届くメッセージ・ログ（セットアップ・更新・エラー）もアプリと同じ言語（日本語／英語）で表示。
- FT8：Pi 経由の CQ AUTO で /1 などの複合コールの相手のとき進まない問題、RR73 の後に 73 を送らずに終わることがある問題を修正。
- mfsk-core を v0.17.0 に更新（Pi 側は Update Pi 後に mfsk-decode を自動再ビルド。CI-V 直結の WASM 版は版を固定したスナップショット v1-b3258f8fd08d0931 を SHA-256 照合して使用）。
- 「MHz」を周波数の数字のすぐ右に表示。ボタンの色の意味を統一（濃い青＝モード、薄い青＝ノブで変える項目、紫＝送信関連、ティール＝画面を開く、濃い緑／黄緑＝OFF／ON、グレー＝使えない）。ACARS をボタン一覧へ、MEM SET を上段へ移動。ACARS 画面も画面オフ設定に従う。
- **Pi API を 4.21 に更新（Admin → Update Pi が必要）。**

### v4.20（2026-12-02・versionCode 173）

**マクロパッド / 外部キーボード対応（目玉）**
- USB/Bluetooth のマクロパッドやロータリーエンコーダーでメイン操作画面を操作できます。ノブ＝選択中項目の UP/DOWN、その他のキーは項目選択・モード・SPK・PTT・VFO に割り当て可能。
- 初期割り当て: キー1=CW / 2=FM / 3=STEP / 4=SPK / 5=PTT / 6=FREQ、ノブ=UP/DOWN、ノブ押し=次の項目。「Macro Pad Keys」画面の Input Test で押したキーを確認できます。
- CH57x 系の小型マクロパッド（USB 1189:8890）へ、アプリから上記の割り当てを書き込めます（スマホに USB で接続）。
- **ショートカットは USB のみ**：パッド／キーボードのショートカットは USB 接続のものからだけ動作。Bluetooth キーボードのキーは通常の文字入力として扱う。
- **USB パッド接続中も画面キーボードを表示**：アプリ表示中は USB パッドをアプリが直接読む（HID インターフェースを占有）ため、Android が「物理キーボードあり」と判断せず、文字入力欄で画面キーボードが出る。アプリを離れるとパッドはシステムに戻る。
- **パッド書き込みで「ノブ押し込み＝⏏」を選択可能**（iPhone/iPad では画面キーボードの表示切替用。Android では「次の項目」として動作）。

**APRS**
- CI-V 直結（Pi なし）でもスマホ単体で APRS を送受信（Wi-Fi CI-V は RS-BA1 音声、Bluetooth CI-V は RS-BA1 ハイブリッド接続またはケーブル接続）。
- Pi 上の自作 APRS 受信デコーダ（DireWolf 不要・1200/9600bps）に対応。受信方式を 自作 / DireWolf / OFF から選択。ステレオで Main/Sub 両方をデコードするため、FTX-1 の M/S 表示・Sub 別周波数でも受信できます。
- CI-V 接続時の APRS 表示を実際の速度（AP12）に修正。

**ACARS 受信（Pi 経由）**
- 131.450MHz の VHF ACARS を Pi で受信・デコードし、機体・メッセージを表示。

**Main/Sub 機（FTX-1 など）**
- 表示と操作側のずれ、MEM 選択が Sub 側に入る問題を修正。接続時にリグの表示をアプリに合わせます。

**安定性**
- CI-V を一度切断した後に再接続できない問題を修正。
- CI-V APRS の送信が時々出ない問題、Bluetooth CI-V で変調が乗らない問題を修正。
- Pi の rigctld 二重起動、CW キーヤー中継が CAT ポートを占有する問題を修正（Pi 側）。

**その他**
- **Pi API を 4.20 に更新（Admin → Update Pi が必要）。**
- CI-V 直結 FT8 のデコーダ（mfsk-core、実行時読み込み）について、読み込んだ .js / .wasm を SHA-256 で照合し、一致した場合のみ実行するようにしました。WebView のキャッシュも使用しません（照合できない・圏外の時は同梱の ft8_lib で復号）。

### v4.11（2026-11-26・versionCode 169）

**WireGuard セットアップの信頼性向上（目玉）**
- WireGuard 導入の前に、入力された DuckDNS のドメイン／トークンで実際に更新を試して検証。失敗（OK 以外）時は大きな警告ダイアログを表示してセットアップを中止し、インポート（続行）に進ませない。読み取りミスやトークン誤りにその場で気づける。

**DuckDNS 取り込みの改善**
- ドメイン欄・トークン欄にクリップボード貼り付けボタン（📋）を追加。カメラ読み取りでの UUID 誤読を回避。トークンは UUID を自動抽出、ドメインは `xxx.duckdns.org` を貼っても `xxx` のみ取り込み。
- ドメイン入力の正規化を追加（`http(s)://`・末尾 `/`・`.duckdns.org` を除去）し、二重ドメイン（`xxx.duckdns.org.duckdns.org`）を防止。

**その他**
- **Pi API を 4.11 に更新（Admin → Update Pi が必要）。** api.py に実機能変更（DuckDNS 検証＋正規化）あり。

### v4.10（2026-11-24・versionCode 168）

**D-STAR テキストメッセージ対応（目玉）**
- 送信メッセージの設定に加え、受信した相手局のメッセージとコールサインを画面に表示。受信メッセージの履歴（受信のみ）を一覧表示。D★表示をタップして送信メッセージを編集。無信号が続くと受信表示を自動クリア。

**SSTV 画像の送受信（試作）**
- FM/SSB で写真を送信（Robot36 / Martin M1・M2 / Scottie S1・S2）し、受信画像をギャラリー表示。エンコード／デコードは Pi 側（pysstv / colaclanth-sstv、アプリ非同梱）。**本機能は試作（プロトタイプ）**で今後改善。
- D-STAR 非対応機（FT-991 等）でも FM ボタン長押しから SSTV メニューを表示。

**その他**
- D-STAR のモード遷移（DR／シンプレックス）を安定化。起動時にリグが DV のとき FM に戻すオプションを追加。
- FT8/FT4 デコーダ（Pi 側 mfsk-core）を v0.16.2 に更新。
- About にオープンソースライセンス表記を追加（SSTV ライブラリ：pysstv=MIT、sstv/colaclanth=GPL-3.0・Pi 側で別プロセス実行・アプリ非同梱）。
- **Pi API を 4.10 に更新（Admin → Update Pi が必要）。**

### v4.03（2026-11-21・versionCode 166）

**SETUP（SSH）画面の改善**
- 「ネットワークから Pi を検索」ボタンを追加。SSH（22番ポート）で同一 Wi-Fi 上を走査し、見つかった Pi をタップして IP を自動入力。セットアップ前の素の Pi でも検索可能（接続画面の自動検索と違い api.py 稼働不要）。
- VNC デスクトップの既定を「無し（None）」に変更（必要なら従来どおり XFCE / PIXEL を選択可）。
- アプリ側のみの変更。Pi API は 4.00 のまま（Update Pi 不要）。

### v3.35（2026-11-09・versionCode 162）

**CW 送信：キーイング速度（WPM）の修正**
- Pi（Hamlib）経由の CW 送信で、WPM スライダーを動かしても速度が変わらない不具合を修正（Pi 側 api.py が送信前に `L KEYSPD` でリグのキーヤー速度を設定）。
- CI-V 直結では、WPM スライダー操作でリグ本体のキーヤー速度（CI-V `0x14 0x0C`）に即設定されるようにし、アプリと本体の速度を常に一致させて送信符号長のずれを防止。

**CW 受信デコードの改善**
- 文頭や短い文字（TU / GA / UR 等）、15〜20WPM のやや遅めの信号での取りこぼしを改善（速度推定の初期シードを見直し、最初の要素でロックが過大化して文頭が崩れる問題を修正。合成信号ベンチの平均復号精度 54%→70%）。

**CI-V 接続時の CW 受信デコード**
- CI-V（RS-BA1）接続でも CW 受信デコードが動作するように修正（従来は Pi 経由の音声のみデコーダに渡っており、CI-V では復号されなかった）。BT CI-V（音声は RS-BA1 WiFi のハイブリッド）も対応。

**CW フィルタ幅**
- CW の既定フィルタ幅（Wid）を 200Hz に変更。接続・MEM 遷移時にリグの粗いフィルタ値で上書きされないように修正。

**Pi API 更新（v3.35）**
- api.py を Android 埋め込み版・iOS 埋め込み版で v3.35 に統一。アプリ側の Pi API バージョン不一致チェックを v3.35 に更新。CW WPM 修正はサーバー側のため、利用には Pi の更新（Admin → Update Pi）が必要です。

### v3.32（2026-11-03・versionCode 158）

**端末内蔵 FT8/FT4 デコーダを ft8_lib（MIT）に統一（ライセンス整理）**
- 端末内蔵の FT8/FT4 デコード・エンコードを ft8_lib（MIT）＋ kissfft（BSD-3-Clause）に統一し、GPL-3.0 の mfsk-core をアプリから除去しました。配布 APK に GPL/コピーレフトのコードを含みません（Google Play 配布に適合。実行コードの実行時ダウンロードも行いません）。CI-V ローカル FT8 は引き続き送受信できます。
- mfsk-core は Raspberry Pi サーバー側で引き続き使用します（別プロセス・アプリ非同梱、HTTP/SSE で通信）。
- オープンソースライセンス表記を追加（About 画面：ft8_lib=MIT、kissfft=BSD-3-Clause、Gradle 依存一覧）。

**FT8 の自動 CQ 不具合を修正**
- FT8 画面を開いたときに意図せず CQ が送信され続ける不具合を修正。Pi 側 `/ft8/start` で前回セッションの送信/CQ/QSO 状態をクリアするようにしました。

**Pi API 更新（v3.32）**
- api.py を Android 埋め込み版・iOS 埋め込み版・FastAPI 配布版で v3.32 に統一。アプリ側の Pi API バージョン不一致チェックを v3.32 に更新。上記 CQ 修正はサーバー側のため、利用には Pi の更新（Admin → Update Pi）が必要です。

### v3.31（2026-11-02・versionCode 157）

**CW 受信デコードの弱信号強化**
- 弱信号で無音に乗るノイズにより単語が繋がる問題を解消し、語間を正しく分離（opening フィルタ）。
- 速度（dit）推定を安定化し、長点が短点に化ける崩れを改善（robust-seed）。タイミング／推定レベルの改善のみで、辞書による過補正は行いません。

**リグ切断の誤検出を緩和**
- 受信音は来ているのに「リグ通信断（⚠）」が一時表示される問題を改善（Pi 側の無応答許容を 6→9 秒に延長＋クライアント debounce）。この改善には Pi の更新が必要です。

**DX コールサインの dit/dah プレビュー**
- DX 欄の下に送信符号（・－）を常時プレビュー。長さに応じてフォント自動調整・表示幅拡大。受信デコード中のコールサインをダブルタップで DX 欄へ。

**Pi API 更新（v3.31）**
- api.py を Android 埋め込み版・iOS 埋め込み版・FastAPI 配布版で v3.31 に統一。アプリ側の Pi API バージョン不一致チェックを v3.31 に更新。利用には Pi の更新（Admin → Update Pi）が必要です。

### v3.28（2026-10-30・versionCode 154）

**API 整合・不具合修正**
- iOS: FT8 の PSKReporter ON/OFF が Pi に届かない問題を修正。正しいエンドポイント `/ft8/pskreporter` へ自局コール/グリッド付き JSON で送信するよう統一（Android・サーバと一致）。
- CW TX シフト時に送っていた未使用 API 呼び出し `/radio/set_cw_base_freq` を削除（Android/iOS）。サーバはキーオン時に現在の VFO 周波数を基準とするため、動作に影響はありません。
- api.py のエンドポイントを Android 埋め込み版・iOS 埋め込み版・FastAPI 配布版の三者で突き合わせ、クライアントが呼ぶ経路をすべてサーバ定義に一致させました。

**その他**
- アプリ内マニュアル（help.html / help_ja.html）とバージョン表記を v3.28 に更新。
- **Pi API は v3.27 のまま変更ありません。本バージョンでは Pi の更新は不要です。**

### v3.27（2026-10-28・versionCode 153）

**画面テーマ**
- 昼/夜（Day/Night）モードを追加（テーマ色ボタン長押しで切替）
- 4配色（OCEAN／AMBER／MONO／AQUA）を共通パレットから生成し全画面で統一（M5Stack v2.20・iOS と共通）

**メモリー（CI-V 直結）**
- リグ本体メモリーの読み込み（本体CH読込）／書き込みに対応
- CI-V 直結でも VFO A/B 切替が可能に

**改善・修正**
- FREQ ボタンの表示が「STEP」に変わってしまう問題を修正
- SOTA スポットのキャッシュを追加（epoch 確認で不要な再取得を抑制）
- 既定の受信／送信サンプリングレートを見直し（高品質側）

**Pi API 更新（v3.27）**
- 受信音声のローパスを 3400Hz に調整（8kHz 全二重ハウリング対策）
- api.py を Android 埋め込み版・iOS 埋め込み版・FastAPI 配布版で v3.27 に統一（create_api.sh の埋め込み api.py も同期）
- アプリ側の Pi API バージョン不一致チェックを v3.27 に更新。利用には Pi の更新（Admin → Update Pi）が必要です

### v3.26（2026-10-27・versionCode 152）

**バンドスコープ / MEM SET**
- バンドスコープ画面に「MEM SET」ボタンを追加（長押しでユーザータブを直接表示）

**バグ修正**
- バンドスコープ表示中に画面オフ（DispOff）設定が無視されて画面が消灯する不具合を修正
- RTTY 送信が一瞬で終わる不具合を修正（Pi 側）：送信中は再生デバイスを明け渡し、残留プロセスを確実に終了

**Pi API 更新（v3.26）**
- api.py を Android 埋め込み版・iOS 埋め込み版・FastAPI 配布版で v3.26 に統一

### v3.25（2026-10-22・versionCode 149）

**新機能: バンドスコープ（Raspberry Pi モード専用）**
- **Sメーター長押し**でバンドスコープ画面を開く
- Hamlib 経由で VFO を STEP 刻みに掃引し、各点の S メーター（`l STRENGTH`）を読み取って簡易スペクトラムを描画する **CATスイープ方式**（リグ内蔵 DSP スペクトラムに非依存）
- **SCAN** で 1 回だけ掃引。連続掃引しないので普段は SPK オンのまま通常受信でき、SCAN 時だけ一瞬受信音が乱れる
- **SPAN** で総スパン幅を切替（10kHz〜40MHz・バンドごとに記憶）。分解能はメイン画面の STEP 設定に追従
- スコープをタップするとその周波数へ**即 QSY**
- 掃引範囲内の **POTA / SOTA スポットをスコープ上にオーバーレイ**表示（表示 ON/OFF・プログラム／アソシエーションでフィルタ可能）
- 送信中は掃引しない。掃引後は周波数・モードを元に戻す（バンドを跨いでリグが自動でモードを変えても掃引前のモードへ復元。掃引中にユーザーがタップ QSY した場合はその QSY 先を優先）

**新機能: ネイティブバンドスコープ（CI-V 直接接続・受信音と両立）**
- IC-705 / IC-9700 等の Icom 機を **CI-V 直接接続（Wi-Fi）** しているとき、リグ内蔵 DSP スペクトラムを **CI-V コマンド `27 00`** で受信して表示
- **VFO を動かさないので受信音を流したまま**広帯域スコープを連続表示（START / STOP）。②の CATスイープと違い掃引による音切れがない
- SPAN はリグ対応の 5k〜500kHz（Center モード）。タップ QSY・POTA/SOTA オーバーレイは②と共通
- 接続方式で自動振り分け: **CI-V 直接（Icom）→ ①ネイティブ / Raspberry Pi → ②CATスイープ**。Yaesu（FTX-1 等）は CAT 非対応のため Pi 経由②のみ
- Android / iOS 両対応

**RTTY**
- チューニングボタンを刷新: 旧「TUNE（AUTO / FIX）」を **AFC** ボタンに変更（短押しで自動ダイヤル追従の ON / OFF 切替、長押しで即 2125 Hz へスナップ。ON 時は緑表示）
- **NET ボタンを新設**: AFC OFF（固定）時に、送信トーンを受信で検出した信号位置（復調位置）へ合わせる。ダイヤルを動かさずに相手の周波数で応答できる。OFF 時は標準トーン 2125 / 2295 Hz 固定
- **ATC ボタンを新設**（Automatic Threshold Control）: 各トーンのマッチドフィルタ出力を自身のピーク基準（緩やかに減衰）で正規化してからマーク／スペース判定を行い、選択性フェージングで弱まったトーンの誤判定を低減（局内のローカル復調時のみ有効）

**Pi API 更新（v3.25）**
- `/radio/scope/sweep` エンドポイントを追加（バンドスコープ用の CAT スイープ。TX 中は掃引せず、`_scope_active` で通常ポーリングと排他）
- mfsk-core を v0.13.1 → **v0.14.0** に更新
- api.py を Android 埋め込み版・iOS 埋め込み版・FastAPI 配布版で v3.25 に統一
- アプリ側の Pi API バージョン不一致チェックを v3.25 に更新

### v3.24（2026-10-18・versionCode 146）

**バグ修正（接続直後の ⚠ 表示）**
- 接続直後に周波数表示の上へ ⚠（リグ通信断）が一時的に表示され、しばらくすると消える問題を修正
  - 接続操作のたびに Pi が rigctld を再起動しており、その数秒間 `rig_ok` が false になっていた。接続直後はリグから最初の正常応答が得られるまで（最長20秒）正常扱いにする（Pi 側 api.py の修正）

**バグ修正（FTX-1 内蔵 APRS モデム）**
- APRS 開始後に AP96→AP12 へ切り替えると、無線機の BEACON TYPE が AUTO から OFF になり APRS が送信されない問題を修正
  - EX/FA 設定コマンドを rigctld の常駐1接続で送り、実行順の入れ替わりを防止
  - 応答を返さない設定コマンドを `W <cmd> 0` で送り、rigctld が約2秒ずつ塞がって自動再起動→設定が失われる問題を解消
  - 開始時・AP12 切替時とも BEACON TYPE を読み返し、AUTO でなければ再設定
- FTX-1 の Main/Sub 切替（FR/VS）・ATU（AC）、FT-991 の BK-IN（BI）・ATU（AC）の設定コマンドも同じ方式（`W <cmd> 0`）で送るよう統一し、rigctld が約2秒ずつ塞がる・実行順が入れ替わる問題を解消

**FT8**
- CQ 自動 QSO：複数局が同時に応答したとき、送信開始が最も早い局（dt 最小）に返信するよう変更（端末内蔵デコード・Pi 側デコードの両方）
- FT8/FT4 の送信音声周波数を無線機ごと・バンドごとに記憶（バンドを変えると前回そのバンドで使った送信周波数へ自動復帰。未設定バンドは従来どおり 1500 Hz）

**RTTY**
- 手動チューニングの可動範囲を拡大（±950 Hz）。AUTO 追従の最大オフセットを RIG CONNECT 画面でユーザー設定可能に（50–950 Hz・既定 500 Hz）
- ピーク表示に 2125 Hz までの調整ヒント（✓整合／範囲外／調整 ±NHz）を追加
- AUTO 追従時、マーク／スペース未検出でピークをリセットし暴走を防止

**Pi API 更新（v3.24）**
- api.py を Android 埋め込み版・iOS 埋め込み版・FastAPI 配布版で v3.24 に統一
- アプリ側の Pi API バージョン不一致チェックを v3.24 に更新

### v3.23（2026-10-17・versionCode 144）

**バグ修正（CW 受信音声の音切れ）**
- CW キーイング直後に受信音声が一瞬途切れる問題を修正
- 受信音声ストリームは接続が生きている限り再起動しないようにし（接続が実際に切れた場合のみ再起動）、送信→受信の復帰で音が途切れずに再開するよう改善

### v3.22（2026-10-15・versionCode 143）

**FT8（CI-V ローカル）**
- ローカル FT8/FT4 デコードを mfsk-core（ラズパイと同じ高精度エンジン）に統一し大幅に高速化。1スロット（15秒）内に確実に完了し、弱信号の復号率も向上
- 自局の送信メッセージが一番下に入ったとき自動スクロールして見えるよう修正

**スポット / MEMSET**
- MEMSET／スポットでセットした周波数が FT8 画面入室後に元へ戻る不具合を修正
- SP2ALART／スポットからの周波数・モード・コールサイン・相手の公園（POTA/SOTA）の引き継ぎを安定化（モード設定のリトライを追加）
  - ※モード設定の信頼性向上には Pi の更新（Admin → Update Pi）が必要

### v3.21（2026-10-14・versionCode 141）

**QSO ログ**
- QRA（相手局の名前）フィールドを追加（ADIF NAME）
- 入力画面は閉じても内容を保持し再度開くと復元（下書き）、Clear ボタンで消去

**FT8**
- デコード行のタップで QSO 開始が確実に開くよう修正（CQ POTA を含む）
- 周波数タップ＝バンドリスト、長押し＝メモリー（競合を修正）

**FT8 / FT4 ログ・外部連携**
- 交信した相手局の POTA/SOTA と自局の運用地を記録
- FT8 自動 QSO の eQSL / Smart Ham Log 自動送付

**その他**
- MEMSET に POTA ハント済みマーク
- RTTY「UR 599 BK」×2 プレビューの不具合を修正
- アプリバンドルのロケールを en / ja に限定（Google Play の自動翻訳失敗を修正）

### v3.20（2026-10-12・versionCode 137）

**バグ修正**
- FTX-1 内蔵 APRS モデム（TX Method: Rig）で APRS を開始しても、無線機の BEACON TYPE が AUTO にならずビーコンが始まらないことがある問題を修正
  - EX 設定コマンドを別々の接続で送っていたため rigctld 内で実行順が入れ替わり、OFF→AUTO が逆転して OFF のまま残っていた。常駐の1接続で順序どおり送るよう変更
  - AUTO 設定後に BEACON TYPE を読み返し、AUTO になっていなければ再設定する確認処理を追加

**Pi API 更新（v3.20）**
- api.py を Android 埋め込み版・iOS 埋め込み版・FastAPI 配布版で v3.20 に統一
- アプリ側の Pi API バージョン不一致チェックを v3.20 に更新

### v3.19（2026-10-10・versionCode 135）

**バグ修正**
- CW キーヤーと受信音声（Wifi_RIG）を同時運用した際に、送信 CW が最初や途中で途切れる「音切れ」を修正
  - CW キー信号（ON/OFF）を UDP で冗長送信（5 回・約 4ms 間隔）し、Wi-Fi 混雑時のパケット欠落による要素抜けを解消（PTT OFF の信頼化と同じ設計思想）
- ファイアウォール（ufw）有効時に「ネットワーク検索」（Pi 自動発見）が効かない問題を修正（UDP 5001 を許可ポートに追加）

**新機能**
- リグ通信断の警告（rig_ok）: Pi が応答していてもリグ（rigctld 経由）と通信できていない場合に警告表示できるよう `/radio/status` に `rig_ok` 判定を追加（旧 api.py は本フィールド非対応のため UPDATE で最新化が必要）

**Pi API 更新（v3.19）**
- api.py を Android 埋め込み版・iOS 埋め込み版・FastAPI 配布版で v3.19 に統一
- アプリ側の Pi API バージョン不一致チェックを v3.19 に更新

### v3.18（2026-10-09・versionCode 134）

**セキュリティ強化**
- WireGuard 設定に ufw ファイアウォール設定を統合（未設定の Pi でも自動導入・有効化。SSH(22)/WireGuard(51820/udp) は常時許可）
- rigctld をループバック（127.0.0.1）限定に変更（LAN からの不正な直接操作を防止）
- デバイスパス検証を追加（パストラバーサル対策）

**バグ修正**
- FT-991 / FT-991A の BK-IN（ブレークイン）が OFF にできない問題を修正（CAT コマンドを公式準拠の "BI" に修正）

**改善**
- CW サイドトーンでアイドル後の最初（まれに2番目）の音が出ないことがある問題を修正（可聴域外の極小ディザでアンプ省電力化を防止）
- CW キーヤー接続中に Wi-Fi 高性能ロックを取得し、省電力による接続断・送信しっぱなしを抑止
- Raspberry Pi をコンソール起動化し、VNC はオンデマンド起動（切断で自動終了）。デスクトップ常駐による音切れ・SYNC 遅延を解消
- WireGuard 設定ファイル名の初期値を WG_Raspi.conf に変更

**Pi API 更新（v3.18）**
- API バージョンを 3.18 に更新、start_rigctld に -T 127.0.0.1 付与、デバイス名検証追加

### v3.17（2026-10-08・versionCode 124）

**バグ修正**
- Update Pi / Setup Pi 後の mfsk-decode ビルド失敗を修正（rustup toolchain install で解消）
- Setup Pi（SSH）が GitHub の古いファイルをダウンロードしていた問題を修正（アプリ内蔵ファイルを SFTP 転送）
- api.py 再起動後に FT8 デコードが停止する問題を修正（SSE 再接続時に ft8Start を自動呼び出し）
- WireGuard Setup 改善（ufw トグル削除・固定 IP 視認性改善・トークン OCR スキャンボタン追加）

**Pi API 更新（v3.17）**
- API バージョンを 3.17 に更新
- mfsk-decode ビルドワーカーの rustup 処理を強化

### v3.16（2026-10-07・versionCode 116）

**新機能: Raspberry Pi ワンタップセットアップ（SETUP 画面）**
- 接続設定画面に「SETUP Pi」ボタンを追加
- Pi の IP アドレス・SSH ユーザー名・パスワードを入力してタップするだけで、クリーンインストール済みの Pi に FastAPI / Hamlib / Direwolf / mfsk-decode を一括インストール
- セットアップは SSH 経由で GitHub から最新スクリプトをダウンロードして実行（5〜10 分）
- セットアップ完了後に mfsk-decode のバックグラウンドビルドを自動トリガー

**Pi API**
- v3.15 から変更なし

### v3.15（2026-10-06・versionCode 114）

**FT8 改善**
- SSE ストリーム切断中に qso_done イベントを受信できなかった場合の QSO 状態リセットを自動化（ウォッチドッグ 60 秒タイムアウト）
- SSE 再接続ウェイトを 3 秒→1.5 秒に短縮
- 全デコードを ~/ALL.TXT に自動保存（WSJT-X 互換）
- LOG ボタン長押し → 最新 500 行の表示・共有・クリア

**RTTY 改善**
- PO（送信出力）・ALC メーター表示を追加
- 送信出力調整ボタンを追加（+5% / -5%、現在値表示）
- TX ゲイン（音量）スライダー範囲を 10〜100% → 1〜100% に拡大
- RST ボタンを拡張（519/529/539/549）
- CQ "73 DE [CALLSIGN] K" ボタンを追加
- 全送信テキストの先頭に "RTRT " を自動付加（RTTY 識別）
- CQ/ANS パネルにコール×1/×2/×3 リピートセレクターを追加

**About 画面**
- mfsk-core バージョン表示を追加（v0.13.1）

**Pi API 更新（v3.15）**
- mfsk-core v0.13.0 → v0.13.1 に更新
- /ft8/all_txt エンドポイント追加（GET で取得、DELETE でクリア）
- /admin/version に mfsk_version フィールドを追加

### v3.14（2026-10-06・versionCode 113）
**RTTY 操作性改善**
- コマンドボタンを CW TX 画面と同じ配色に統一（送信マクロ: 紫、CQ REPEAT/TX: 緑、STOP: 赤）
- コマンドボタン長押しで TX テキストフィールドに流し込み（修正後に TX / TX×2 で送信可能）
- TX ゲイン調整ボタンを追加（10〜100%、シークバーで設定）
- FT-991A バンド別キャリア周波数補正機能を追加（HF / 50 / 144 / 430 MHz 各バンドで個別設定可）

**Pi API**
- v3.13 から Pi API に変更なし。「Update Pi」は不要です。

### v3.13（2026-10-04・versionCode 110）
**新機能: QSO ログ**
- 交信記録をアプリ内に保存（コールサイン・RST 送受信・バンド・モード・周波数・日時）
- POTA / SOTA 参照符号フィールド（相手局・自局）対応
- ADIF 形式でエクスポート（選択した QSO のみ、または全件）
- 登録済み QSO の後から修正にも対応

**修正**
- Pi API バージョン照合を "3.13" に修正（About 画面で "3.12 is required" と表示されていた問題を修正）

**Pi API 更新（v3.13）**
- FT8 デコード深さのデフォルトを 3（deep）→ 1（fast）に変更（速度と精度のバランス改善）
- mfsk-decode を mfsk-core v0.13.0 に更新（FT8/FT4 デコード精度向上）
- PTT 音声送信の BrokenPipeError を捕捉しクラッシュを防止
- setup_fastapi_radio.sh の改善（libncurses-dev、rpath 追加、venv 修復強化、Direwolf 自動検出）

### v3.12（2026-10-03・versionCode 105）
**RTTY 改善**
- 受信チューニングを刷新: スクロール式ウォーターフォールに代えて現在フレームのスペクトラム
  表示（`RttySpectrumView.kt`）を採用。ヒステリシス付きオートチューンで Mark/Space を追従
- Tune ボタン長押しで FIX モード: オートチューンを止め、スペクトラムのタップでデコード位置を移動
- 受信レベル表示、標準トーン（2125/2295 Hz）への自動フォールバックを追加
- 送信経路を自動選択に統一（Pi 経由の AFSK 音声送信）。シリアル FSK の選択肢は CAT ポートと競合して
  制御を失うため UI から削除。ダイヤルオフセット（Mark トーン分、FT-991A の DATA SHIFT 分）を自動補正
- 接続断などで周波数が不明な間は送信しない
- CI-V 直接接続時は RTTY を使用不可に変更（送受信とも Pi の音声経路に依存するため）
- RTTY 画面（SPK OFF）を離れるときに Pi の受信音声ストリームを止めないよう修正
  （同じ Pi に接続中の他クライアントの音声が途切れていた）

**修正・改善**
- Pi の FastAPI 再起動後に周波数 0 のまま固まる状態を検出し、30 秒間隔の制限付きで自動的に
  `/radio/open` を再発行（rigctld の復旧）
- FT8 画面の入退出で FT8 用 ALSA デバイス設定を適用・解除
- 「Update Hamlib」: 完了マーカーを `install_hamlib.sh` の出力（`=== 完了 ===`）に合わせ、
  ビルド成功後も 60 分待ってタイムアウトになっていた問題を修正

**Pi API 更新（v3.12）**
- 「Update」→「Update Pi」で Raspberry Pi 側を更新してください
- リグ選択・音声デバイス選択をファイルに保存し、FastAPI 再起動後も自動復旧経路を維持
  （音声デバイス選択は :8000 / :50000 の 2 プロセス間で共有）
- 受信音声チェーンのゲインを +20 dB → +6 dB に変更（クリッピング解消・RTTY デコード改善）
- 既に同じレートで配信中の場合は再接続時に FT8 キャプチャを止めない（音切れ解消）
- 診断用エンドポイント `/admin/amixer` を追加（`/radio/rtty_fsk_tx` は実験的エンドポイントで、アプリからは未使用）
- mfsk-decode を mfsk-core v0.12.0 に更新（FT4 デコード・既知コールサインのハッシュ対応）

### v3.11（2026-09-28・versionCode 96）
- iOS 版と合わせたバージョン統一リリース
- CW TX シフト使用時の周波数ドリフトをさらに改善

### v3.10（2026-09-23〜28・versionCode 88〜95）
- RTTY 送受信機能を追加（FT8 ボタン長押し）
- BLE/USB リモート CW 送信の安定性改善、CW TX 周波数シフトのドリフト修正
- STEP エンコーダ操作後 2 秒で FREQ に自動復帰
- FT4 ウォーターフォール速度バグ修正（WiFi CI-V モード）、コンパウンドコールサイン対応
- minSdkVersion 21 → 24、R8 有効化、`enableEdgeToEdge()` 適用
- Pi API 3.10（FT4 TX 周期検出改善、Direwolf / aplay クラッシュ対応）

### v3.05（2026-09-20）
**新機能**
- FT8 / FT4 ローカルデコード対応（CI-V モード）
  - ft8_lib（NDK JNI）による端末上オンデバイスデコード
  - Wi-Fi CI-V: RS-BA1 音声ストリーム（8kHz）入力
  - Bluetooth CI-V: BT SCO 音声（12kHz）入力
- FT8 画面にリアルタイムウォーターフォール表示追加（`WaterfallView.kt`）
- CI-V Bluetooth 接続対応（`CivBtService.kt`）
  - IC-705 等へ Bluetooth RFCOMM（SPP）で直接接続
  - `CivBtAudio.kt` で BT SCO 受信音声をスピーカー再生
- メモリ/スポット呼び出しダイアログ（`MemoryDialogFragment.kt`）
  - プリセット周波数・ユーザーメモリ・POTAスポット・SOTAスポット（4タブ）
- APRS 受信局リスト画面（`AprsReceivedFragment.kt`）
  - 受信ステーション一覧、距離・方位コンパス表示（`CompassView.kt`）
- SP2ALERT 連携（`Sp2alertReceiver.kt`）
  - POTA/SOTA スポット通知アプリから Intent で周波数・モードを自動設定
- POTA ハンターログ取得（`PotaHuntLogActivity.kt`）
  - pota.app ログイン経由でハンター履歴を取得・表示
- アプリ内ヘルプ画面（`HelpActivity.kt`、`help.html` / `help_ja.html`）

### v3.04
**修正**
- PTT 音声送信（TX）中に発生していた Broken Pipe エラーを修正（Pi 側 audio_tx ストリームの安定性向上）
- SOTA スポット画面で同一局・同一サミットの重複エントリが表示される問題を修正（最新スポットのみ表示）

**Pi API 更新**
- Admin →「Update Pi」で Raspberry Pi 側を更新してください

### v3.00（2026-09-11）
**変更（破壊的）**
- FT8/FT4 デコードをサーバーサイド（Pi 上の `jt9`）に移行
  - WebFT8（WebView + WASM）を廃止
  - WebFT8 HTTPS サーバー（ポート 8443）を廃止
  - `LocalPiProxy.kt`（SSL プロキシ）を削除
  - `androidx.webkit` 依存を削除

**新機能**
- FT8 デコード結果を SSE でリアルタイム配信（`/ft8/rx_msgs`）
- ネイティブ RecyclerView UI（暗色テーマ、モノスペースフォント）
- メッセージタップで TX 欄に自動入力（CQ→応答、レポート→RR73、RR73→73）
- CQ のみ表示フィルター（SwitchCompat）
- QSO ログ（ADIF エクスポート）
- `create_api.sh` で jt9（wsjtx パッケージ）を自動インストール
- 旧 webft8 systemd サービスをアップグレード時に自動停止・無効化

### v2.17（2026-07-07）
**修正**
- PiP（縮小）モードから復帰した際にパネルボタンが上段4つしか表示されない問題を修正

### v2.16
**修正**
- RIG CONNECT 画面の「USE CI-V」ラベルから `[TEST]` 表記を削除

### v2.15
**修正**
- CI-V 接続時のコールサイン欄から「FT8」表記を削除

### v2.14
**新機能**
- IC-705 / IC-9700 への直接 Wi-Fi CI-V 接続対応

### v2.13
**改善**
- CW 打鍵時の SPK 音切れタイミング改善

**新機能**
- PiP（ピクチャー・イン・ピクチャー）対応
- エッジ・ツー・エッジ表示に正式対応

### v2.12
**新機能**
- Hamlib 4.7.2 ソースビルド対応
- Update 画面新設

### v2.03
**新機能**
- FT8/FT4 デコード（webft8 ベース）・マルチプロファイル対応

---

## ライセンス

使用ライブラリのライセンスは各ライブラリのドキュメントを参照してください。

### オープンソースクレジット

**アプリ同梱（APK に含まれる・パーミッシブライセンス）**

ネイティブ（`libft8jni.so`）:
- **ft8_lib**（© Kārlis Goba）: 端末内蔵の FT8/FT4 エンコード・デコード — MIT
- **kissfft**（© Mark Borgerding）: FFT（ft8_lib 内で使用）— BSD-3-Clause

依存ライブラリ（Gradle・すべてパーミッシブ）:
- **AndroidX / Jetpack**（core, appcompat, activity, constraintlayout, navigation, lifecycle, viewpager2, recyclerview, security-crypto, CameraX 等）— Apache-2.0
- **Material Components for Android** — Apache-2.0
- **Kotlin Coroutines**（kotlinx-coroutines）— Apache-2.0
- **OkHttp**（com.squareup.okhttp3）— Apache-2.0
- **Gson**（com.google.code.gson）— Apache-2.0
- **osmdroid** — Apache-2.0
- **ExoPlayer** — Apache-2.0
- **usb-serial-for-android**（mik3y）— MIT
- **JSch**（mwiede/jsch, SSH）— BSD-3-Clause（revised BSD）
- **Google Play services / ML Kit**（play-services-location, mlkit-text-recognition）— Google の独自ライブラリ（Google Play Services 利用規約）。APK には `.so` を含まず Play 開発者サービス経由で利用。

※ 上記はいずれも GPL/コピーレフトではありません。MIT/BSD/Apache-2.0 の帰属表示は本節および端末内 About 画面「Open Source Credits」に記載しています。

**Raspberry Pi サーバー側（アプリには同梱せず、Pi 上で公式ソースからビルドして動作）**
- **WSJT-X / jt9**: FT8/FT4 デコーダー（Pi サーバーサイドデコード）— GPL-3.0-or-later
- **mfsk-core**（© JL1NIE）: FT8/FT4 デコーダー（Pi サーバーサイド）— GPL-3.0
- **Hamlib / rigctld**: 無線機制御ライブラリ — LGPL-2.1
- **Direwolf**: AX.25/APRS モデム — GPL-2.0
- **minimodem**（© Kamal Mostafa）: RTTY モデム — GPL-3.0

> **ライセンス方針**: 端末アプリ（APK/IPA）には GPL/コピーレフトのコードを一切含みません。端末内蔵の FT8/FT4 は MIT の ft8_lib のみを使用します。GPL/LGPL のソフトウェア（WSJT-X・mfsk-core・Hamlib・Direwolf 等）はすべて Raspberry Pi 上で動作する独立したサーバーソフトで、アプリとは HTTP/SSE で通信します（結合著作物ではありません）。<br>
> v3.32 で、従来 CI-V ローカルデコードに同梱していた mfsk-core（GPL-3.0）をアプリから除去し、端末内蔵デコーダを ft8_lib（MIT）に統一しました。
