# Wifi_RIG_CTRL v5.021 リリースノート

**バージョン**: 5.021（Android versionCode 188）
**リリース日**: 2026-12-30

Android 版だけの更新です。Raspberry Pi（Pi API 5.02）・iOS（5.02）・M5（4.21）は変更ありません。これらのファイルは `v5.02` フォルダのものを使ってください。

## Android（v5.02 からの変更点）
- F2A Keyer Link：USB でつなぐと、「開くアプリ」の候補に Wifi_Rig_CTRL も出るようにしました。選ぶとアプリが開き、Link につながります
- F2A Keyer Link：見分け方を USB の番号から製品名に変えました。Link の新しいファーム Ver1.09 をつないでも「unsupported」と表示されません。以前のファームもそのまま使えます
- RIG CONNECT 画面の「終了」ボタンを右上に移しました。画面をスクロールしても押せます
- Pi API は 5.02、M5 ファームウェアは 4.21 のままです。v5.02 で Update Pi を済ませていれば、もう一度行う必要はありません

Link を同時に使えるアプリは1つだけです。F2A Keyer と使い分ける方は、「開くアプリ」の画面で「1回のみ」を選んでください。

---

# Wifi_RIG_CTRL v5.021 Release Notes

**Version**: 5.021 (Android versionCode 188)
**Release date**: 2026-12-30

This is an Android-only update. The Raspberry Pi (Pi API 5.02), iOS (5.02) and M5 (4.21) parts are unchanged. Use the files in the `v5.02` folder for them.

## Android (changes since v5.02)
- F2A Keyer Link: when you connect it by USB, Wifi_Rig_CTRL is now offered as one of the apps to open. Choosing it opens the app and connects to the Link
- F2A Keyer Link: it is now recognised by its product name instead of its USB ID, so Link firmware Ver1.09 no longer shows "unsupported". Earlier firmware still works
- The "End" button on the RIG CONNECT screen is now at the top right and stays visible while you scroll
- Pi API stays at 5.02 and the M5 firmware at 4.21. If you already ran Update Pi for v5.02, you do not need to run it again

Only one app can use the Link at a time. If you also use F2A Keyer, choose "Just once" when Android asks which app to open.
