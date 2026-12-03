# Wifi_RIG_CTRL v4.22 リリースノート / Release Notes

**バージョン / Version**: 4.22（Android versionCode 176 / iOS 4.22 (92) / M5 4.21（変更なし / unchanged） / Pi API 4.22）
**リリース日 / Release date**: 2026-12-03

---

## 日本語

本バージョンは、**Raspberry Pi に接続できなくなる問題（接続が 10 秒でタイムアウトする）の修正**に絞ったアップデートです。修正は Pi 側（api.py）で、アプリ側は期待する Pi API バージョンと表示バージョンの更新のみです。

### Pi 接続の修正（Pi 側）
- アプリから Pi に接続できなくなる（`/rigs` などの呼び出しが 10 秒でタイムアウトする）問題を修正しました。
  - RTTY 受信の切断・再接続を繰り返すと、Pi の音声配信スレッドがロックを保持したまま、GC で同じスレッド上に走ったジェネレータの後始末が同じロックを取りに行き、自分自身とデッドロックしていました。
  - その後は購読待ちで同期 API 用のスレッドプール（40 本）が使い切られ、接続を含むすべての同期 API が応答しなくなっていました（実機の py-spy で確認）。
- 対策: 購読ロックを再入可能にし、ロック保持中のキュー操作をやめ、購読のロック待ちに 3 秒の上限を設け、RTTY 受信の待ち受けに 1 秒のタイムアウトを追加しました。
- 起動時にスレッドプールの上限を 40 → 100 に拡大しました（`journalctl -u fastapi` に `[lifespan] thread pool limit -> 100` が出ます）。

### アプリ（Android / iOS）
- 期待する Pi API バージョンを 4.22 に更新し、表示バージョンを 4.22 にしました。機能の変更はありません。

### M5 ファームウェア
- Core2 / Core2Tough / CoreS3SE / M5StopWatch は v4.21 のまま変更ありません（本フォルダには v4.21 のバイナリとソースをそのまま同梱しています）。

### Pi の更新について
- 本バージョンは **Pi API を 4.22 に更新**します。**Pi の更新（Admin → Update Pi）が必要**です（更新しないとアプリに Pi API 不一致の警告が表示され、上記の修正も反映されません）。
- 既に接続できない状態の Pi は、`sudo systemctl restart fastapi` で一度復旧してから Update Pi を実行してください。

---

## English

This release is a focused fix for **the app no longer being able to connect to the Raspberry Pi (connections timing out after 10 seconds)**. The fix is on the Pi side (api.py); the apps only update the expected Pi API version and the displayed version.

### Pi connection fix (Pi side)
- Fixed the app failing to connect to the Pi (`/rigs` and other calls timing out after 10 s).
  - After repeated RTTY RX disconnects and reconnects, the Pi's audio fan-out thread could deadlock with itself: while it held the subscriber lock, a generator's cleanup ran on the same thread during garbage collection and tried to take the same lock again.
  - From then on, every new subscriber waited on that lock, exhausting the 40-thread pool used by synchronous API calls, so all synchronous calls including connect stopped responding (confirmed with py-spy on the device).
- Hardening: the subscriber lock is now re-entrant, queue work no longer runs while holding it, subscribe waits are capped at 3 s, and RTTY RX has a 1 s timeout.
- The thread pool limit is raised from 40 to 100 at startup (`journalctl -u fastapi` shows `[lifespan] thread pool limit -> 100`).

### Apps (Android / iOS)
- Expected Pi API version is now 4.22 and the displayed version is 4.22. No functional changes.

### M5 firmware
- Core2 / Core2Tough / CoreS3SE / M5StopWatch stay at v4.21 (this folder ships the v4.21 binaries and sources unchanged).

### Updating the Pi
- This release updates the **Pi API to 4.22**. **Update the Pi (Admin → Update Pi)** — otherwise the app shows a Pi API mismatch warning and the fix is not applied.
- If a Pi is already stuck, run `sudo systemctl restart fastapi` once to recover, then run Update Pi.
