Wifi RIG CTRL  Raspberry Pi セットアップガイド（v5.06）

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
配布ファイル
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
api.py                    : FastAPI サーバー本体（v5.06）。APRS 受信デコーダ・ACARS 受信デコーダを内蔵
cw_bridge.py              : CW USB/NCM 中継スクリプト
setup_fastapi_radio.sh    : Pi 環境構築スクリプト（初回のみ）
create_api.sh             : api.py・mfsk-decode ビルド・更新スクリプト
set_api_key.sh            : API Key 設定スクリプト
setup_ft8_encode.sh       : ft8_encode バイナリビルドスクリプト（FT8 TX 用）
setup_netwk.sh            : ネットワーク設定スクリプト
install_hamlib.sh         : Hamlib 4.7.x ソースビルドスクリプト
update_pi.sh              : macOS から api.py / mfsk-decode を Pi へ転送する開発用スクリプト（Mac用）
mfsk-decode/              : FT8/FT4 デコーダ（Rust）ソース。create_api.sh / Update Pi が Pi 上でビルドします
ft8_encode_main.cpp       : ft8_encode のソース（setup_ft8_encode.sh / create_api.sh が使用）

※ Pi 側スクリプトはすべて ${SUDO_USER:-$(whoami)} で実行ユーザーを取得します。
   ユーザー名 "pi" である必要はありません（任意のユーザー名で動作します）。
※ update_pi.sh（Mac 用）だけは接続先ユーザー名が必要です。既定は Mac のユーザー名で、
   環境変数または引数で指定できます：  PI_USER=jiro PI_HOST=raspizero.local bash update_pi.sh

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
v5.06 での変更点（Pi 側 / api.py）
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
・API_VERSION を "5.06" に更新（アプリの Admin → Update Pi で更新してください。Update Hamlib は不要です）
・Wi-Fi 見張り（wifi-watchdog）：ルーターの応答が1回抜けただけで使用中の Wi-Fi をつなぎ直し、受信音が約7秒途切れていました。約5秒おきに3回続けて応答がない時だけ、つなぎ直すようにしました（setup_fastapi_radio.sh と create_api.sh。導入済みの Pi は Update Pi で更新されます）
・SSTV 送信：送信中は周波数などの問い合わせと受信音の取り込みを止めるようにしました。送信が途切れることがありました
・SSTV 受信：画像が終わったことを行の合図で見分けるようにしました。スケルチが開いていると 99% のまま止まって見えることがありました
・SSTV 受信：Robot36・Martin の行の長さを直し、ヘッダを読み違えたときは付け直してもう一度復号します
・上記以外のスクリプト・mfsk-decode（mfsk-core 0.18.0）は v5.04 と同じです

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
v5.04 での変更点（Pi 側 / api.py）
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
・API_VERSION を "5.04" に更新（アプリの Admin → Update Pi で更新してください。Update Hamlib は不要です）
・リグ本体の NR の操作
    - GET／POST /radio/rig_nr（on=1|0、level=段階）を追加。/radio/status に nr_on（1／0／-1=不明）・nr_level・nr_max を追加
    - FTX-1 は CAT の RL、FT-991 は NR と RL、ほかの機種は Hamlib の NR を使います（FTX-1・FT-991 は実機では未確認）
・Pi 側の NR（afftdn。/radio/noise_reduction の 1〜5）は廃止しました。呼ばれても何もしません
・FT8／FT4：相手の返事が復号できたら、ほかの局の復号を待たずに次の文へ進みます
・FT8／FT4：送信が始まった後に相手の 73 が復号できたら、送信を止めるか次の CQ に進みます。RR73 を3回送っても返事がなければ終えます
・上記以外のスクリプト・mfsk-decode（mfsk-core 0.18.0）は v5.02 と同じです

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
v5.02 での変更点（Pi 側 / api.py・cw_bridge.py）
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
・API_VERSION を "5.02" に更新（アプリの Admin → Update Pi で更新してください。Update Hamlib は不要です）
・リグの USB ポートの RTS／DTR で CW を打鍵できるようにしました（PC キーイング）
    - /cw/open に keying=rts|dtr を追加。cw_bridge.py を --mode keying --line rts|dtr で起動します
    - リグの CAT で使用中のポートは断ります。押しっぱなしは 3 秒で止めます
・アイコム機の変調入力（MOD Input）の自動切り替え（アプリの設定で ON にしたときだけ）
    - 接続中は音声＝MIC+USB・データ＝USB。全クライアントの通信が 30 秒途絶えると、接続前の設定に戻します
・Main／Sub 機（FTX-1・IC-7110・IC-9700・IC-7610）の2波受信（デュアルワッチ）の切り替え
    - /radio/dualwatch?on=0|1 を追加。/radio/status・/radio/vfo_current に dualwatch（1／0／-1=不明）を追加
    - /radio/vfo_toggle?two=1 で Main ⇔ Sub だけを切り替えます（two なしは従来どおり。M5 版はこちらを使うので、M5 の更新は不要です）
    - IC-9700・IC-7610 は CI-V で扱うようにしました（Yaesu 用の命令を送り、周波数が読めなくなっていた問題を修正）
・アプリの Update Pi で cw_bridge.py も更新するようになりました
・上記以外のスクリプト・mfsk-decode（mfsk-core 0.18.0）は変更ありません

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
v5.00 での変更点（Pi 側 / api.py）
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
・API_VERSION を "5.00" に更新（アプリの Admin → Update Pi で更新してください）
・Icom IC-7110 に対応
    - Hamlib 4.7.2 は IC-7110 に未対応のため、install_hamlib.sh / setup_fastapi_radio.sh がビルド時に専用の定義
      （機種番号 3711・CI-V アドレス BAh・ic7100.c を元に作成・LGPL）を追加します。IC-7110 を使う方は Update Hamlib も1回実行してください
      （Hamlib 本体が IC-7110 に対応した後は、本体の定義をそのまま使います）
    - MAIN／SUB の表示・切り替え・入れ替え（/radio/vfo_toggle, /radio/vfo_swap、/radio/status の vfo_side / sub_*）
    - rigctld を止めずに CI-V を1フレームずつ中継する /radio/civ_exchange（D-STAR の設定・受信コール用）
・CW 定型文（/cw/send_morse）：送信時間を符号の長さから計算（短い文で長く待ちすぎる・数字の多い文が切れる問題を解消）
・FTX-1 の CW 定型文：TEXT メモリー5 への書き込みと再生で送るようにしました（Hamlib 4.7.2 の方法では送信されないため）
・/radio/bkin_delay を追加（Icom のブレークインの種類とディレイ）
・アンテナチューナーを ON にできなかったとき、その結果をアプリに返します
・VPN（WireGuard）の設定に PersistentKeepalive を入れないようにしました（約2分おきに音や操作が止まることがあるため）
・同じリグにつなぎ直したとき、モード一覧（/radio/caps）から D-STAR や C4FM が消えることがある問題を修正
・送信直後などのエラー応答を、モード名として記録していた問題を修正
・/ft8/all_txt にコールサインでの絞り込み（call=）を追加
・cw_bridge.py / set_api_key.sh / setup_netwk.sh / setup_ft8_encode.sh / update_pi.sh / mfsk-decode（mfsk-core 0.18.0）は変更ありません

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
v4.50 での変更点（Pi 側 / api.py）
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
・Pi 側の変更はありません。API_VERSION は "4.25" のままです（アプリを 4.50 に更新しても Update Pi は不要です）
・api.py / create_api.sh / setup_fastapi_radio.sh / install_hamlib.sh / set_api_key.sh / cw_bridge.py / update_pi.sh /
  setup_netwk.sh / setup_ft8_encode.sh は v4.25 と同じです

v4.25 での変更点（Pi 側 / api.py）
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
・API_VERSION を "4.25" に更新（アプリの Admin → Update Pi で更新してください）
・FT8 自動送信（AUTO／CQ AUTO）：自局の送信が周期の境界をまたいだとき、次の周期（相手の返信）の録音を捨てていたのをやめました
    - FT8 は復号待ち＋PTT／エンコード＋12.64 秒の音声で、送信の末尾が次の周期に食い込みやすく、そのたびに相手の返信を捨てて
      同じ文を送り続ける（次に進まない）原因になっていました。FT4 は収まるため起きていませんでした
    - 送信の末尾は無音にしてあるので、そのまま録音して相手の返信を復号します
・遅れて始まった送信は、周期の終わり（0.1 秒前）までに終わるよう先頭を削ります（削るのは全体の 1/4 まで。WSJT-X の遅れ送信と同じ考え方）
・mfsk-core は v0.18.0 のまま（mfsk-decode の変更なし）
・create_api.sh の埋め込み api.py は 4.25 で作り直しました。api.py / create_api.sh 以外のスクリプト（setup_fastapi_radio.sh /
  install_hamlib.sh / set_api_key.sh / cw_bridge.py / setup_netwk.sh / setup_ft8_encode.sh / update_pi.sh / mfsk-decode）は
  v4.24 から変更ありません

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
v4.24 での変更点（Pi 側 / api.py）
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
・API_VERSION を "4.24" に更新（アプリの Admin → Update Pi で更新してください。v4.23 では Pi API は 4.22 のままでした）
・mfsk-core v0.17.0 → v0.18.0 に更新
    - api.py の _CARGO_TOML、create_api.sh の新規セットアップ用 Cargo.toml、mfsk-decode/Cargo.toml の tag を v0.18.0 に変更
    - mfsk-decode の main.rs は変更なしでビルドできます。FT8 の録音 24 本で解読数は v0.17.0 と同じ（合計 377）
    - Update Pi のあと mfsk-decode を自動で再ビルドします（Pi Zero 2W で 15〜30 分）
・/admin/version の mfsk_version を「実際にビルドできた版」（~/mfsk-decode/BUILT_TAG）にしました
    - これまでは api.py に書いた版を返していたため、ビルドに失敗しても新しい版に見えていました
    - 未ビルドは "not built"、v4.24 より前にビルドしたものは "unknown"。mfsk_wanted に api.py が求める版も返します
    - BUILT_TAG はビルドに成功したときだけ書きます（Update Pi 後の /admin/build_mfsk、create_api.sh の新規セットアップ、update_pi.sh）
・api.py / create_api.sh / update_pi.sh / mfsk-decode/Cargo.toml 以外のスクリプト（setup_fastapi_radio.sh / install_hamlib.sh /
  set_api_key.sh / cw_bridge.py / setup_netwk.sh / setup_ft8_encode.sh）は v4.22 から変更ありません

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
v4.22 での変更点（Pi 側 / api.py）
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
・API_VERSION を "4.22" に更新（アプリの Admin → Update Pi で更新してください）
・アプリから Pi に接続できなくなる（/rigs などが 10 秒でタイムアウトする）問題を修正
    - RTTY 受信（/rtty/rx）の切断・再接続を繰り返すと、音声配信スレッド（_FfmpegMgr._reader）がロックを保持したまま、
      GC 経由で同じスレッド上に走ったジェネレータの finally → unsubscribe() が同じロックを取りに行き自己デッドロック。
      以後 subscribe 待ちで同期 API 用スレッドプール（40 本）が使い切られていました（py-spy で確認）
    - _subs_lock を RLock 化、ロック内では購読者一覧のコピーのみ、subscribe のロック待ちに 3 秒上限、
      unsubscribe の Timer 起動をロック外へ、rtty_rx の out_q.get() に 1 秒タイムアウト
・起動時にスレッドプール上限を 40 → 100 に拡大（journalctl -u fastapi に "[lifespan] thread pool limit -> 100" が出ます）
・api.py / create_api.sh 以外のスクリプト（setup_fastapi_radio.sh / install_hamlib.sh / set_api_key.sh / cw_bridge.py /
  setup_netwk.sh / setup_ft8_encode.sh / update_pi.sh / mfsk-decode）は v4.21 から変更ありません

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
v4.21 での変更点（Pi 側 / api.py）
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
・API_VERSION を "4.21" に更新（アプリの Admin → Update Pi で更新してください）
・アプリの表示言語（X-App-Lang: ja/en）を受け取り、Pi からアプリへ返すメッセージ・ログを日本語／英語で切り替えます
    - setup_fastapi_radio.sh / install_hamlib.sh / set_api_key.sh は環境変数 WRC_LANG=en で英語表示（未指定は日本語）
・非選択側 VFO の周波数・モードを /radio/status の sub_freq / sub_mode / sub_label で返します
    - Main/Sub 機（FTX-1 など）は 2波表示（M/S・S/M）のときのみ。A/B 機は FT-991 と、Hamlib で
      VFO を切り替えずに読める（Targetable FREQ）機種のみ。読めない機種では空のままです
・FT8 CQ AUTO：/1 などの複合コールの相手で進まない問題、RR73 の後に 73 を送らず終わることがある問題を修正
・mfsk-core v0.16.2 → v0.17.0 に更新（mfsk-decode/Cargo.toml の tag を v0.17.0 に変更。Update Pi 後に自動再ビルド）

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
v4.20 での変更点（Pi 側 / api.py）
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
・API_VERSION を "4.20" に更新（アプリの Admin → Update Pi で更新してください）
・APRS 受信デコーダを内蔵（DireWolf 不要・1200/9600bps）
    - 受信方式を 自作／DireWolf／OFF から選択できます（/aprs_rx_decoder）
    - ステレオで Main/Sub の両方をデコードするため、FTX-1 などで M/S 表示・Sub 別周波数でも受信できます
    - デコーダ本体は api.py に埋め込まれており、起動時に ~/aprs_afsk1200.py として書き出されます（別配布不要）
・VHF ACARS（131.450MHz）受信デコーダを内蔵（/acars/start・/acars/stream ほか。依存は numpy のみ）
・rigctld の二重起動を防止（リグのオープン処理を排他化）
・CW キーヤー中継（cw_bridge）が CAT／PTT と同じシリアルポートを指定された場合は起動しないよう修正
・update_pi.sh（Mac 用・開発者向け）が create_api.sh も転送・実行するよう変更

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
v3.15 での変更点（Pi 側 / api.py）
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
・mfsk-core v0.13.0 → v0.13.1 に更新
    - mfsk-decode/Cargo.toml の tag を v0.13.1 に変更

・/admin/version に mfsk_version フィールドを追加
    - api.py 内の _CARGO_TOML 定数からバージョン文字列を読み取って返す

・API_VERSION を "3.15" に更新

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
v3.13 での変更点（Pi 側 / api.py）
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
・FT8 デコード深さパラメータの改善
    - _ft8_decode_depth のデフォルトを 3（deep）→ 1（fast）に変更。
      通常環境では fast（sync>=3.0, 75候補）で十分な精度と速度のバランスが取れる
    - mfsk-decode の新 API（DecodeRequest / on_result）に対応し、
      パラメータ名を --sic-rounds から --depth に変更
    - 1=fast（sync>=3.0, 75候補）/ 2=normal（sync>=1.0, 200候補）/ 3=deep（sync>=0.5, 300候補）

・PTT 音声送信の BrokenPipeError 対処
    - aplay の早期終了時に stdin 書き込みで BrokenPipeError が発生するケースを
      明示的に捕捉して「TX may be partial」として継続（クラッシュを防止）

・setup_fastapi_radio.sh の改善
    - libncurses5-dev → libncurses-dev（最新 Debian/Ubuntu の正式パッケージ名）
    - apt インストールに curl を追加
    - /usr/local/bin/rigctl を明示的に参照し、apt 版が混在してもバージョン判定が正確に
    - ./configure に rpath を追加（-Wl,-rpath,/usr/local/lib）し、
      apt 版 libhamlib（soname 同一）より /usr/local/lib を確実に優先
    - venv 破損検出と修復ロジックを改善（OS 更新で Python が上がった場合も自動対応）
    - Direwolf バイナリを自動検出（/usr/local/bin 優先, 次 apt 版）して systemd ExecStart に反映

・mfsk-decode を mfsk-core v0.13.0 に更新
    - v0.12.0 の DecodeResult/Decoder API から DecodeRequest/on_result パターンに移行
    - FT4 デコードに同様の新 API を適用

・API_VERSION を "3.13" に更新

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
スクリプトの役割
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
setup_fastapi_radio.sh  : Pi 環境構築（初回のみ）
                          ※ create_api.sh を内部で自動実行するため
                          ※ このスクリプト一発で FT8 を含む全機能が使える
create_api.sh           : api.py・mfsk-decode・ft8_encode の更新（バージョンアップ時）
                          ※ アプリの「Update Pi」ボタンはこのスクリプトを Pi に送って実行します
set_api_key.sh          : API Key の設定・変更・削除
setup_ft8_encode.sh     : FT8 TX 用バイナリビルド（FT8 TX を使う場合のみ）
install_hamlib.sh       : Hamlib 4.7.x ソースビルド（アプリの「Update Hamlib」ボタン相当）

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
ポート構成
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
8000  : メイン API（CAT 制御・APRS 制御・FT8 デコード結果 SSE）
50000 : 音声ストリーミング専用（fastapi-audio）
8888  : M5 Server UDP (NCM / WiFi)
8889  : cw_bridge UDP クライアント受信ポート
14652 : CI-V ブリッジ（IC-705／IC-9700 の D-STAR で ON にしたときだけ）。ufw を使っていて接続できないときは、このポートが
        許可されているか確認してください。認証がないため、許可するのは家庭内 LAN／VPN だけにしてください

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
① Raspberry Pi OS のインストール
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Raspberry Pi Imager でイメージを作成:
  https://www.raspberrypi.com/software/

  イメージ  : Raspberry Pi OS Lite (64bit)
  Hostname  : raspizero（推奨）
  ユーザー名: 任意（スクリプトはユーザー名に依存しません）
  SSH       : 有効にする
  SSID      : イメージ作成時に設定

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
② セットアップスクリプト実行（SSH の場合）
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  ssh <ユーザー名>@raspizero

  SSH ログイン後、下記「③ セットアップスクリプト実行」のコマンドを貼り付けて実行してください。

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
② （別手順）GUI デスクトップからのセットアップ
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  Raspberry Pi にモニター・キーボードを接続してデスクトップ環境で使う場合の手順です。
  ※ Raspberry Pi OS Lite は GUI がありません。GUI を使う場合は Raspberry Pi OS（フル版）を
     Raspberry Pi Imager で書き込んでください。

  1. デスクトップで右クリック → "Open Terminal" または LXTerminal を起動
  2. 下記「③ セットアップスクリプト実行」のコマンドをターミナルに貼り付けて実行

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
③ セットアップスクリプト実行
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
--- ネットワーク設定（任意・Raspberry Pi Zero 2W 推奨）---
※ Raspberry Pi Zero 2W を使用する場合は、このスクリプトでネットワーク設定を行うことを推奨します
wget https://raw.githubusercontent.com/ji1ore/Wifi_Rig_CTRL/main/v5.04/RaspberryPiSetup/setup_netwk.sh
chmod +x setup_netwk.sh
bash setup_netwk.sh

--- 環境構築（FT8 含む全機能セットアップ・UpdatePi 相当）---
BASE=https://raw.githubusercontent.com/ji1ore/Wifi_Rig_CTRL/main/v5.04/RaspberryPiSetup
wget $BASE/setup_fastapi_radio.sh
wget $BASE/create_api.sh
wget $BASE/set_api_key.sh
wget $BASE/api.py
wget $BASE/cw_bridge.py
chmod +x setup_fastapi_radio.sh create_api.sh set_api_key.sh
sudo bash setup_fastapi_radio.sh

  ※ sudo で実行してください（systemd サービス登録に必要）
  ※ 完了後に sudo reboot で再起動してください
  ※ インターネット接続が必要（Hamlib, Direwolf, Rust/mfsk-core をダウンロード）
  ※ api.py を同じフォルダに置くことで「Update Pi」ボタンと同等の最新版が
    初回から適用されます

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
④ 動作確認
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
サービス状態確認:
  sudo systemctl status fastapi fastapi-audio direwolf

ログ確認:
  sudo journalctl -u fastapi -f
  sudo journalctl -u fastapi-audio -f

API バージョン確認:
  curl http://localhost:8000/admin/version
  （API Key を設定している場合は  -H "X-API-Key: あなたのキー"  を付けてください）

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
⑤ アプリ接続設定
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
アプリの RIG CONNECT 画面:
  ホスト名  : raspizero（または IP アドレス）
  API Port  : 8000
  Audio Port: 50000

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
⑥ API Key 認証の設定（任意）
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
bash ~/set_api_key.sh あなたのシークレットキー
bash ~/set_api_key.sh ""   # 無効化

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
⑦ FT8 TX 機能の有効化（任意・create_api.sh が自動ビルドに失敗した場合のみ）
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
FT8/FT4 送信を使う場合、通常は create_api.sh が ft8_encode を自動ビルドします。
失敗した場合のみ手動で:
  wget https://raw.githubusercontent.com/ji1ore/Wifi_Rig_CTRL/main/v5.04/RaspberryPiSetup/setup_ft8_encode.sh
  wget https://raw.githubusercontent.com/ji1ore/Wifi_Rig_CTRL/main/v5.04/RaspberryPiSetup/ft8_encode_main.cpp
  chmod +x setup_ft8_encode.sh
  bash setup_ft8_encode.sh

  ※ /usr/local/bin/ft8_encode バイナリがビルドされます（g++, cmake が必要）
  ※ このバイナリがなくても FT8 受信・デコードは可能です

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
⑧ api.py の更新方法
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
【推奨】アプリの「Update Pi」ボタンで更新
  v2.03 以降が動作中であれば、ボタン一発で最新 api.py に更新されます。
  （api.py 送信 → create_api.sh 実行 → Pi 再起動 → mfsk-decode ビルド。Pi Zero では数分〜十数分）

【GitHub から再取得】
  Pi に SSH でログイン後:
  wget -O ~/create_api.sh https://raw.githubusercontent.com/ji1ore/Wifi_Rig_CTRL/main/v5.04/RaspberryPiSetup/create_api.sh
  chmod +x ~/create_api.sh
  sudo bash ~/create_api.sh

【手動】scp で直接転送
  scp api.py <ユーザー名>@raspizero:~/fastapi/api.py
  ssh <ユーザー名>@raspizero "sudo systemctl restart fastapi fastapi-audio"

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
RTTY 送信について（v3.12 から変更なし）
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
・アプリ（Android / iOS）の RTTY 送信は Pi 経由の AFSK 音声送信です。リグをデータモード
  （LSB/USB のデータ入力）に切り替え、PTT を ON にして音声を送出します
・送信時のダイヤルオフセット（Mark トーン分、FT-991A では DATA SHIFT メニューの 1000 Hz 分）は
  アプリ側で自動補正します。FT-991A の DATA SHIFT を 0 にしている場合は補正が合わなくなります
・/radio/rtty_fsk_tx（シリアル DTR/RTS キーイング）は実験的エンドポイントで、アプリからは使用しません

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
cw_bridge.py の起動方法
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
USB-NCM モード (ATOM S3 Lite):
  python3 ~/cw_bridge.py --mode ncm

シリアルモード (ATOM Lite, 従来通り):
  python3 ~/cw_bridge.py /dev/ttyUSB0
