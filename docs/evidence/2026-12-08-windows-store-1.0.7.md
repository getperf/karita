# Windows Store 1.0.7 更新

2026-12-08（JST）。ソースは main。origin/main（fb9983a）を feat/bookshelf-loan-filters へ取り込み、main へマージした。

- 前回：1.0.6.0（Submission 7）は 2026-11-07 にストアで公開済み。Partner Center の Store presence で確認し、保留中の提出なし。
- アプリ版 1.0.7+6、MSIX 1.0.7.0 / x64 / Getperf.karita。iOS が 1.0.6+5 を使ったため build 番号は 6。
- 変更（1.0.6 以降）：
  - 貸出：台帳から追加を廃止し、カーリルで探す（新しい本）に一本化（387ab52）。
  - 貸出：カーリルを開く前に、予約画面で登録途中の本を確認する（ac48c36）。
  - 本棚：予約中・貸出中の絞込み、手続きの区分・日付の表示（3bdf3cc）。
  - 貸出：狭い幅では状態ボタンを書影の下へ出す（cae41f0）。
- 成果物：apps/karita/build/msix-store/karita-store.msix。
- SHA-256：A97DDC3FBFE03F3191A1B02DFB74CC8F76F78BA2C113866DDB70B5F28F397376。
- tools/build-windows-store.ps1で生成。build/release-inputのDesktop OAuth設定と.env（KARITA_DEMO=off）を使用。同梱資格情報はkarita-core-desktop.jsonのみ（client_id・client_secret・auth_uri・token_uri）。token・.env・Android資格情報の混入なし。LICENSEとNOTICES.Zを同梱。
- 単体試験：karita_app 283、karita_contract 13、karita_cover 12、karita_domain 32、karita_handoff 104、karita_platform 165、karita_platform_flutter 50、karita_public_api_client 83、karita_sync 95、karita_ui 381、tools/conformance 121（skip 1）すべて成功。
- WACK：build/wack/20261208-064741/report.xml。終了0、総合PASS。任意FAILはアーカイブファイルの使用量（NOTICES.Z）とブロック済みの実行可能ファイルの2件。前回と同種。
- Store経由の更新、Google認証・同期・再起動後保持の実機受入は未実施。

## リリースノート案（日本語）

- 新しい本の追加を「カーリルで探す」に一本化しました。
- カーリルを開く前に、予約画面で登録途中の本を確認できるようにしました。
- 本棚で予約中・貸出中の本を絞り込めるようにし、手続きの区分と日付を表示するようにしました。
- 狭いウィンドウ幅で、貸出の状態ボタンが潰れないようにしました。

## 提出

未提出。Partner Center で Start update から Submission 8 を作成し、1.0.7.0 へ差し替える。手動公開設定を維持する。
