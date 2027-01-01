<p align="center">
  <img src="./assets/banner.jpg" alt="bb-spec — A light-weight protocol for building trust" width="100%" />
</p>

<h1 align="center">📐 BB-Spec</h1>

<p align="center">
  <strong>曖昧な要件を出荷可能なコードまで運ぶ、PRD 駆動の Claude Code パイプライン。</strong>
</p>

<p align="center">
  各ステージはトレース可能・再開可能・敵対的に検証済み —— Go / Vue + bun / TDD / Git 規律のスタック制約スイート付き。
</p>

<p align="center">
  <a href="https://github.com/0xBB2B/bb-spec/actions/workflows/ci.yml?query=branch%3Amain"><img src="https://img.shields.io/github/actions/workflow/status/0xBB2B/bb-spec/ci.yml?branch=main&style=for-the-badge&logo=github&label=CI" alt="CI ステータス" /></a>
  <a href="https://github.com/0xBB2B/bb-spec/releases"><img src="https://img.shields.io/github/v/release/0xBB2B/bb-spec?include_prereleases&style=for-the-badge&logo=github&color=blue" alt="GitHub release" /></a>
  <a href="https://github.com/0xBB2B/bb-spec/stargazers"><img src="https://img.shields.io/github/stars/0xBB2B/bb-spec?style=for-the-badge&color=yellow&logo=github" alt="GitHub Stars" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-blue.svg?style=for-the-badge" alt="MIT License" /></a>
  <a href="https://docs.anthropic.com/en/docs/claude-code/overview"><img src="https://img.shields.io/badge/Claude%20Code-Plugin-D97757?style=for-the-badge&logo=anthropic&logoColor=white" alt="Claude Code Plugin" /></a>
  <a href="https://bb-spec.0xbb.me/"><img src="https://img.shields.io/badge/Homepage-bb--spec.0xbb.me-D97757?style=for-the-badge" alt="ホームページ" /></a>
</p>

<p align="center">
  <a href="./README.md">简体中文</a> · <a href="./README.en.md">English</a> · <a href="./README.zh-TW.md">繁體中文</a> · <strong>日本語</strong> · <a href="./README.ko.md">한국어</a>
</p>

<p align="center">
  <a href="#-解決する課題">解決する課題</a> ·
  <a href="#-インストール">インストール</a> ·
  <a href="#-日常コマンド">日常コマンド</a> ·
  <a href="#-コアパイプライン-prd--ship">パイプライン</a> ·
  <a href="#-ステージ一覧">ステージ</a> ·
  <a href="#-付属の制約-skills">制約 Skills</a> ·
  <a href="#-デフォルトで有効な-hooks">Hooks</a> ·
  <a href="#-設計の系譜先行事例と比較">設計の系譜</a>
</p>

---

## ✨ 解決する課題

**このパイプラインが信頼できる理由** —— すべての受け渡しが**ディスク上のファイル**であり、チャット内の一時記憶ではない。これが再開可能・AI 交代可能・端から端までトレース可能な根本である。

- **3 エージェント隔離実行** —— Impl エージェントは*物理的に PRD を見ない*、テストのみ見るため「意図に合わせてごまかす」ことが不可能;テスト、実装、レビューは互いに見えない 3 者がそれぞれ完成。
- **唯一の受け渡しとしてのディスクドキュメント** —— 各ステージの受け渡しはチャット記憶ではなくファイル、そのためセッション横断、`/clear`、さらには別モデルへの引き継ぎでもロスレス再開可能。
- **コード ⇄ PRD を git で双方向に辿れる** —— コードが唯一の情報源、PRD は「なぜ」だけを書き、同じ場所の TECH.md に技術決定と決定者を記録する;各 commit に要件マーカーを付けるので、機能からコードへ、関数から当時の要件と取捨へ辿れ、人手で同期が必要な・陳腐化しうるルール文書を間に挟まない。

---

## 📦 インストール

BB-Spec は**4 つの独立インストール可能なサブ plugin** に分割 —— 必要な制約レイヤーのみインストール。

まず一度 marketplace を追加(Claude Code 内で実行):

```bash
/plugin marketplace add 0xBB2B/bb-spec
```

次に必要なレイヤーをインストール:

| サブ plugin | 何が手に入るか | インストールコマンド |
|---|---|---|
| **bb-spec-core** _(推奨ベース)_ | TDD / バージョンポリシー / Git 規律 / コード規律 / テストの消音 + 3 つの受動 hook | `/plugin install bb-spec-core@0xbb2b` |
| **bb-spec-workflow** _(コア機能)_ | prd → plan → exec → doc-update → revise → git-push(+ 任意 test-webview / test-api e2e)、quiz 理解度チェック、git-clone ワンショット初期化 + 8 サブエージェント | `/plugin install bb-spec-workflow@0xbb2b` |
| **bb-spec-backend** | Go / REST API / DB / 認証 / 認可 / 可観測性 / サービスガバナンス / 設定制約 | `/plugin install bb-spec-backend@0xbb2b` |
| **bb-spec-frontend** | Vue 3 + TS + Vite + Tailwind + bun スタック & エンジニアリング規約 | `/plugin install bb-spec-frontend@0xbb2b` |

必要に応じて選択 —— 例えば規律とワークフローのみでスタック意見なし:`bb-spec-core` + `bb-spec-workflow`;フルセット:4 つすべて。

または `~/.claude/settings.json` に手動追加(必要なものだけ enable):

```json
{
  "extraKnownMarketplaces": {
    "0xbb2b": {
      "source": { "source": "github", "repo": "0xBB2B/bb-spec" }
    }
  },
  "enabledPlugins": {
    "bb-spec-core@0xbb2b": true,
    "bb-spec-workflow@0xbb2b": true,
    "bb-spec-backend@0xbb2b": false,
    "bb-spec-frontend@0xbb2b": false
  }
}
```

---

## 🚀 日常コマンド

まだインストールしていない場合は、先に[インストール](#-インストール)を参照してください。

日常的に手動で打つ 7 コマンド:

| コマンド | 何をするか | いつ使うか |
|---|---|---|
| `/prd` | 質疑→明確化→分解、要件が揃ったら技術選定とアルゴリズムを選んでもらい、PRD(技術決定がある時は TECH.md も)+ AGENTS.md を書き出し、読んで要件を承認すると plan → exec → doc-update を自動実行;plan の技術変更がある時は止まって項目ごと(フィールドごと)に確認を求める | 新規要件の着手時、マージ済み機能の振る舞いを変える時 |
| `/prototype` | まずプロジェクトルートの DESIGN.md を読み(無ければ起草)、変更箇所を含むページ全体をプロジェクトどおりに描き、プロトタイプ用サブエージェントに依頼して共通のブループリント外枠で HTML プロトタイプを作り(メインの会話は依頼と伝達のみ)、DESIGN.md を新規作成・変更する時はまず「デザイン規約」ページを描いて確認を取り、承認されるまで修正。`/prd`・`/revise` が UI 変更時に自動で呼び出す | 要件フローを通さず、まず見た目を確認したい時 |
| `/revise` | 根本原因で診断→的を絞った修正→回帰検証、完了後に doc-update を自動実行 | バグや期待と異なる結果が出た時 |
| `/git-push` | pre-review セルフチェック + push + PR 作成 | PR を出す時 |
| `/quiz` | 本ブランチの PRD とコード変更から選択式の問題を出し、このブランチが実際に何をしたか、望んだものかを確認する。間違えたら、自分の理解不足か AI のズレかを選ぶ。各ブランチで最も重要なポイントを最大 3 つ選んで出題(できるだけ機能・アルゴリズム・分岐判断から 1 つずつ) | プッシュ前に AI が作ったものが望みどおりか確認したい時。`/git-push` のテスト後にも自動チェックし、未出題・誤答の問題があれば 1 回出題 |
| `/exec` | 中断箇所から plan の実行を再開 | 中断や `/clear` の後 |
| `/doc-update` | リポジトリ全体のドキュメントとコードの一貫性をチェック | リポジトリ全体を点検したい時(`/exec`・`/revise` の終了時に本ブランチの範囲は自動チェック済み) |

初回セットアップは `/git-clone`(リモートプロジェクトをローカルに取得 + `.bb-spec.yaml` を生成);任意コマンド:`/test-webview` / `/test-api`(フロント / バックエンド e2e)。

---

## 🔁 コアパイプライン `prd → ship`

```
 (任意) /git-clone ──► リモート取得 + .bb-spec.yaml 生成
   │
 /prd ══► /plan ══► /exec ══► /doc-update ──► /git-push
 何を作るか どう作るか Red→Green ドキュメント同期 pre-review+PR 作成
                    →Review

 ══► 自動で接続(plan の技術変更、TECH.md 以外の技術を使う時、設計判断がある時は停止)
 ──► ユーザーが手動で実行

 (任意) /test-webview · /test-api — PR 前の追加チェック:
        フロント e2e / バックエンド e2e、/doc-update と /git-push の間に挿入

 /quiz(いつでもセルフチェック)— PRD とコード変更から選択式の問題を出し、誤答は理解不足か AI のズレかに振り分ける
        /git-push はテスト後に自動チェックし、未出題・誤答の問題があれば 1 回出題し、未処理のズレや誤答があれば push しない

 /revise(いつでも介入、根本原因でルーティング、完了後に /doc-update を自動実行)
   PRD 欠陥 → 本ブランチの PRD を修正   ·   実装ドリフト → TDD で修正   ·   大きな要件変更 → /prd

 /doc-update(手動) — リポジトリ全体のドキュメントとコードのドリフト走査 → デフォルトはドキュメントを更新、
                      コードがプロジェクト制約に違反する場合のみ止まって確認 → /revise へルーティング
```

### 🎯 ステージ一覧

- **`/git-clone`** — *ワンショット onboarding*:リモートリポジトリをローカルに取得し `.bb-spec.yaml` を書き出す。
  - **AskUserQuestion 2 連発**:① 単一リポ / マルチリポワークスペース(ディレクトリ構造を決定) ② `base_dir`(以降すべての bb-spec 成果物の配置を決定)
  - **マルチリポワークスペース**は共通の親ディレクトリを作り各メンバーリポジトリを個別に clone(ビルドツールが期待する相対配置を復元)、ネスト禁止・上書き禁止
  <details><summary>詳細</summary>

  - 責務を厳格に絞る:**コード取得 + `base_dir` 書き込みのみ**、コードは読まず・依存もインストールしない

  </details>

- **`/prd`** — 新規要件の唯一の入口、**「何を作るか・なぜ作るか」**に答える。マージ済み機能や導入前の古いコードの振る舞いを変える時も、どんなに小さくてもここから始める(例:タイムアウトを 120 秒から 600 秒に変える、ボタンの文言を「送信」から「保存」に変える)。新しい PRD に今回のトレードオフを残す。
  - 質疑前置(結論が「やる価値なし」でも可)→ 段階的明確化 → 分解、整合の段階は**読み取り専用**、要件が画面に関わる場合は先に HTML プレビューページを出して確認を取る;PRD を書き出した後、ダイアログで読了と**要件の承認**を確認、承認後は `/plan` → `/exec` → `/doc-update` を自動実行;書き出す前に技術選定とアルゴリズムの候補と推奨を挙げて項目ごとに選んでもらい(新技術を選べば導入に同意したことになる)、結果を決定者(ユーザー指定 / ユーザーが AI の提案を採用)とともに PRD ディレクトリの TECH.md に記録;plan でテーブル構造・API・データ形式・設定を追加または変更する時はフィールドごとにもう一度確認を求める
  - **PRD**(`docs/prd/<日付>.<テーマ>/`:背景、目標、非目標、ユーザーストーリー、テスト可能な制約と受け入れ基準、決定記録)と **AGENTS.md**(プロジェクト全体に効く制約、例:「ジェネリクス禁止」)を書き出す
  - 以降の各 commit に `Requirement: <PRD ディレクトリ名>` マーカーを付与:`git log -L :関数:ファイル` でその関数を変更した要件を一覧でき、対応する PRD の決定記録を読めば当時の設計理由がわかる
  <details><summary>詳細</summary>

  - 他の人が書いた要件ドキュメントは `/prd @doc.md` で取り込める(ローカルの `.md`、`.txt`、`.pdf`、複数同時も可):原文を出典付きの項目に分け、既存コード・AGENTS.md・制約系 skill との衝突を 1 件ずつ確認し、章ごとに分けて全項目を確認してもらい、問題のある項目は 1 件ずつ詰めてから PRD に書き直す;原文各項目の行き先は決定記録の原文対応表に残る
  - PRD は本ブランチ内では変更可(実装中に方針の問題が見つかれば直接修正)、マージ後は凍結;**コードが「今どう動くか」の唯一の情報源**、PRD は「なぜ」だけに答え、技術決定は同じ場所の TECH.md にある
  - マルチリポジトリのワークスペースに対応(例:`docs/` と各サービスが独立リポジトリ):PRD と AGENTS.md はドキュメントリポジトリに置き、各リポジトリの commit すべてにマーカーを付与

  </details>

- **`/plan`** — PRD → 自己完結型・**関数レベル**の実装計画、**「どう作るか」**に答える。
  - 1 ファイル 1 独立問題、関数名と責務まで詳細化;宣言的成果物(DDL / API 契約 / データ形式 / 設定)は**最終成果物を直接インライン**、exec がそのまま書き出す
  - `/prd` から自動呼び出し;プロジェクトで既に使っている技術と TECH.md で決まった技術・アルゴリズムだけを使い、それを超える場合は止まって選んでもらい TECH.md に書き込む;plan がテーブル構造・API・データ形式・設定を追加または変更する時(技術変更)は、各項目のフィールドを 1 行ずつサマリーに並べ(変更は旧 → 新で示す)、フィールドごとに確認を取ってから `/exec` を実行、技術変更がなければそのまま `/exec` を実行
  <details><summary>詳細</summary>

  - plan は実行中だけ存在し、全完了後に `/exec` が削除 —— PRD との重複を避ける;削除前に、確認済みのテーブル・API・データ形式・設定の原文を TECH.md に移して残す

  </details>

- **`/exec`** — **3 エージェント隔離実行**、不正対策のコア設計。
  - *Test* エージェントは PRD の制約のみ読んで失敗テストを書く(Red)
  - *Impl* エージェントは **PRD を見ない**、テスト + 関数リストのみ見て実装を書く(Green)、「意図に合わせて不正」できない;新技術の導入は TECH.md で決まったものに限る
  - *Review* エージェントは PRD の受け入れ基準と AGENTS.md に照合し、堅牢性/セキュリティの観点でもチェック、読み取り専用
  <details><summary>詳細</summary>

  - *Review* は問題を 1 件指摘するたびに、リポジトリ内の同種の箇所も併せて列挙。確認できたものは同じラウンドで修正し、指摘されたテスト不足もその場で補う
  - 各ステップの進捗を `PROGRESS.md` に記録、token 枯渇でも**ロスレス再開**可能
  - 実装中に方針の問題が見つかったら止まって選択を求める:コードを直す / 今回の PRD を直す / 一時停止;小さな変更はその場で修正、大きな変更は `/prd` に戻って再承認
  - 全完了後に `/doc-update` の仕上げモードを自動実行、今回の PRD と README などのドキュメントを実際の成果物に追従させる

  </details>

- **`/doc-update`** — ドキュメントとコードの**一貫性チェック**。
  - 4 種類の検出:doc-stale(ルートドキュメントの陳腐化)/ prd-stale(本ブランチの PRD と成果物の不一致)/ code-violation(コードが AGENTS.md に違反、または DESIGN.md と不一致)/ agents-conflict(プロジェクト制約同士の矛盾)
  - **コードが真実、ドキュメントはコードに合わせる**;コード変更は必ず先に確認し、`/revise` 経由で TDD へ;マージ済みの PRD はどのモードでも触らない
  - **仕上げモード**(`--tail`):`/exec`・`/revise` の終了時に自動呼び出し、本ブランチの変更範囲だけを扱う
  <details><summary>詳細</summary>

  - プロジェクトルートの **ARCHITECTURE.md** 概要(どんなモジュールがあり、どこにあり、どう連携するか。テーブルと API は概要のみ、別に「技術スタックとアルゴリズム」の節があり名前だけを書く)を維持:全体モードでは無ければコードを読んで起草し、承認後に書き出す。仕上げモードでは本ブランチでのモジュールの追加・削除・移動、テーブルや API グループの変更に合わせて自動で追従。AI は現状把握時にまずこれを読んでモジュールを特定し、それからコードを読む

  </details>

- **`/quiz`** — 理解チェック:選択式の問題で、このブランチが実際に何をしたか、望んだものかを確認する。
  - 出題の材料は本ブランチの PRD、コード変更、commit 本文のみ。正解は実際のコードから取り、`ファイル:行番号` または PRD の原文を添える
  - 間違えた時はユーザー自身が選ぶ:「理解が違っていた」なら別の問題で再挑戦(同じ箇所で最大 2 回)、「これは望んだものではない」ならズレとして記録し、`/revise` または `/prd` への行き先を示す
  - 各ブランチで最も重要なポイントを最大 3 つ選んで問題リストに保存(できるだけ機能・アルゴリズム・分岐判断から 1 つずつ、間違えたときの損失が最も大きいもの)。選んだ問題にすべて正解で合格。コードが変わったら元の答えをまず確認し、答えが変わったものだけ再出題。すべて合格した後は新しい問題を追加しない
  <details><summary>詳細</summary>

  - 問題リストはローカルのキャッシュディレクトリに保存し、git には入れない。コードが変わったかはファイル内容で比較するので、rebase で進捗は失われない
  - リストファイルを自分で開いたり別の AI に聞いたりするのは止められない。理解を促すだけで、強制ではない

  </details>

- **`/git-push`** — ユーザートリガーの push + PR フロー(単一 / マルチリポジトリ)。
  - `ocr`([open-code-review](https://github.com/alibaba/open-code-review))がインストールされている場合、rebase 直後に `ocr review` を 1 回実行:Claude が指摘を 1 件ずつコードで検証し、修正を推奨する項目を 🔴/🔶/🔷 の優先度順に一覧化、選んだ項目を `/revise` で修正
  - AGENTS.md または本ブランチの PRD がある場合、または本ブランチの commit がマージ済み PRD を指す場合、まず**ブランチ規範セルフチェック(pre-review)**を実行:サブエージェントがプロジェクト制約、PRD、commit 本文の変更説明 vs ブランチ diff を比較、違反を反復修正
  - **6 セクションの PR 説明**(背景 / 要件 / アプローチ / 結果 / テスト / 規範、< 50 行)を起草、そのまま PR body として使用
  <details><summary>詳細</summary>

  - 全テスト通過後に `/quiz` を呼び、**プッシュ前の理解チェック**を実施:ユーザーがズレと記録してまだ処理していない項目や今回の誤答があれば停止、ズレは修正に回すか、撤回して現状を受け入れるかを選べ、撤回したものは PR 説明に記載、「今回はスキップ」も選べる(未処理のズレがある場合はスキップ不可)、結果は PR 説明に記載、例:「プッシュ前の理解チェック:合格(3/3)」
  - PR タイトルはリポジトリの commit スタイルに合わせ、説明に `Requirement:` マーカーを付与;リポジトリは squash マージのみ許可する必要あり(GitHub は「Allow squash merging」のみかつ既定メッセージを「Default to pull request title and description」に、メインブランチのルールセットの「Allowed merge methods」も Squash のみ、GitLab は「Fast-forward merge」、squash を「Require」、squash メッセージテンプレートを `%{title}`・空行・`%{description}` に)、各 PR はメインブランチに 1 つの commit として入り、メッセージは PR のタイトルと説明、開発途中で覆した commit はメインブランチに入らない

  </details>

- **`/revise`** — いつでも介入可能な例外処理。
  - まずコードを読んで現状を確認し、`git log -L` で関連 PRD を辿ってから、逸脱を**根本原因で 3 分類**:*PRD 欠陥*、*実装ドリフト*、*要件変更*
  - 要件が変わった場合(*PRD 欠陥*、*要件変更*):本ブランチの PRD だけを修正し、その決定記録に追記;PRD がマージ済みか存在しない場合は止まって `/prd` で新しい PRD を作る
  - バグ・セキュリティ・堅牢性の問題(*実装ドリフト*):PRD がマージ済みでもここで修正し、修正理由とトレードオフ(何を選び、何を退け、なぜか)を commit 本文に書く
  <details><summary>詳細</summary>

  - 根本原因を特定したら、同じ原因の影響を受ける他の箇所(呼び出し箇所と同じ書き方の誤り)をすべて検索して一覧で報告し、報告された箇所と同じラウンドでまとめて修正。判断が必要な箇所があるときだけ止まって確認
  - 作業中に見つけた無関係な問題は記録するだけで手を付けない。`/exec`・`/revise` の仕上げ時と `/git-push` のプッシュ前に一覧にまとめて一度だけ確認し、選ばれたものは現在のブランチで修正して同じ PR に入れる
  - 今回バックグラウンドで起動した常駐サービス(dev server、プレビューサーバーなど):`/exec`・`/revise` の仕上げ時と `/git-push` で main に戻る前に一覧で示し、残すものを確認する(既定はすべて停止)。worktree モードでは worktree を削除する前にそのまま停止する。サブエージェントは既定でフォアグラウンドでコマンドを実行し、報告を返す前に自分が起動したプロセスを止める。10 分を超えるスクリプトはプラグイン同梱の `run-in-group.sh` でプロセスグループとして起動・待機・停止する
  - 修正が必要なすべての review 指摘はここに集約
  - 修正後に `/doc-update` の仕上げモードを自動実行

  </details>

- **`/test-webview`** — (任意) フロントエンド / ウェブプロジェクトの**インタラクション受け入れ**。
  - Docker フルスタック起動(初回確認後に記憶、終了後 `down -v` でクリーンアップ)、ブラウザ MCP で実ブラウザを駆動
  - **各ケースに隔離されたシリアルサブエージェントを割り当て**、数百ケースでもメインコンテキストを溢れさせない;全工程シリアル(ブラウザ単一インスタンス)
  - ケースは本ブランチの PRD の受け入れ基準と検証パスから自動生成(マージ済みの過去 PRD は読まない);実行前に**カバレッジ整合**、ギャップを暗黙に見逃さない;失敗は `/revise` へ
  <details><summary>詳細</summary>

  - ブラウザ MCP(playwright / chrome-devtools)が必要

  </details>

- **`/test-api`** — (任意) バックエンド**API e2e**。
  - `compose.e2e.yaml` でフルスタック起動、md ケースを**機械的に単一ファイルの Bun TS runner にレンダリング**、`bun run` で一発実行
  - **サブエージェントゼロ、並列ゼロ** —— HTTP は決定的スクリプト、時計状態は共有のため並列禁止
  - **時間依存ルール**(token 期限切れ、注文タイムアウト、ポイント期限)は `/test/advance-time`、`/test/backdate`、`/test/trigger-job` プロトコルでテスト
  <details><summary>詳細</summary>

  - アプリ側は**2 つのイメージを出力**:test イメージは `/test/*` ルート + `ENV TESTAPI=1` 搭載;本番イメージは `/test/*` ソースを**物理的に除外**;`/test/healthz` プローブが失敗したら中断、フォールバック禁止

  </details>

**同梱されるもの**

- **8 個のオーケストレーションサブエージェント**(上記ステージに駆動される):`test-engineer` / `impl-engineer` / `prd-reviewer` / `webview-test-runner` / `pre-reviewer` / `prototype-designer` / `code-investigator` / `script-runner`
- **3 つの受動 hook**(自動発動):main コミットブロック、依存バージョンセルフチェック、バックグラウンドスクリプトをポーリングしない

---

## 🧩 付属の制約 Skills

上記のパイプラインにルールを供給する —— 必要なレイヤーのみインストール。

### bb-spec-core — 汎用規律

- **`tdd-workflow`** — Red-Green-Refactor 規律、追加 / 修正 / 削除 3 シナリオの標準フローをカバー
- **`version-policy`** — プロジェクトにまだない新技術(ライブラリ、フレームワーク、言語、データベース、ミドルウェア、ツール、イメージ、CI Action、外部サービス)を導入する前に、項目ごとに用途とそれでなければならない理由を挙げ、ユーザー承認後にのみ使用、プラグインのデフォルトスタックやユーザー指名のものも同様(`/prd` の技術方針の議論で選ばれ TECH.md に書かれたものは承認済みとみなす);バージョン固定前に依存の公式最新版を確認、訓練記憶に頼ることを禁止
- **`git-workflow`** — ブランチ決定、段階的 commit、6 セクション PR 説明、マージ後クリーンアップ
- **`code-constraints`** — コード規律:コメントは原則書かず、理由が読み取れない時だけ書く;求められていない機能・抽象化・防御を禁止;変える必要のあるコードだけ変える
- **`silent-testing`** — テストの消音:音を鳴らすプロジェクトでは、テスト実行・サービス起動・画面比較のどれもスピーカーから音を出さず、音のテストは通常どおり合否を判定;消音できないテストは先に飛ばし、最後にまとめて一度だけユーザーに確認

### bb-spec-backend — バックエンドスタック制約

- **`golang-constraints`** — Go のフルライフサイクル:3 層アーキテクチャ、単一実装の interface 禁止、テストは本番設計に従属
- **`golang-testing`** — Go テスト構成:テストファイルと実装ファイルを 1:1 で対応、既定で table-driven + t.Run サブテスト、関数フィールド式 mock、カバレッジ目標
- **`api-design`** — REST 設計:リソース命名、ページネーション、`A-BBB-CCCC` 構造化エラーコード
- **`database-constraints`** — アプリ層 UUIDv7 主キー、ソフトデリート + 複合 UNIQUE、DB 管理タイムスタンプ、エンドツーエンド UTC
- **`auth-constraints`** — 認証(authN):デュアル token(JWT + 不透明 refresh)ローテーション + リプレイ検出、スライディング有効期限、argon2id
- **`authz-constraints`** — 認可(authZ):デフォルト拒否、判定集中、粗粒度ロール + 細粒度リソース ownership の 2 段階チェックで IDOR 防止
- **`observability-constraints`** — ログ / トレース / メトリクスを OTel ベースで:一度組み立て、構造化 JSON + 安定 trace_id、ステータスコード→ログレベルを一か所で対応付け
- **`service-constraints`** — ランタイムガバナンス:シャットダウンはタイムアウト付き、書き込み冪等性、リトライは冪等な操作のみバックオフ付き、エラーコード変換は境界層のみ
- **`config-constraints`** — 設定キャリアの 3 分類:env/secret は起動必須かつホット更新不可、yaml/configmap はホット更新可能なデフォルト値、DB は動的ビジネス設定;コア認証情報を DB に降ろす場合は envelope encryption 必須

### bb-spec-frontend — フロントエンドスタック制約

- **`vue-constraints`** — Vue 3 + TypeScript + Vite + Tailwind + bun スタック制約(デフォルトスタックは導入前にユーザー承認が必要、ユーザーは否決可能)
- **`frontend-constraints`** — エンジニアリング規約:未知のエラーコードは汎用メッセージを表示、サーバー状態とクライアント状態を分離

---

## 🔄 バージョンと更新 / Versioning

```bash
claude plugin update bb-spec-workflow@0xbb2b   # ターミナルから特定のサブ plugin を更新
```

まとめて更新するには:セッションで `/plugin` を実行し、**Marketplaces** タブで `0xbb2b` を選び、**Update marketplace** を選択。

4 つのサブ plugin は単一の同期されたバージョンラインを共有。

---

## 🪝 デフォルトで有効な Hooks

各 hook は「その関心事を担当するサブ plugin」と一緒に配布 —— 対応する plugin をインストールして初めて利用可能。

| Hook | 所属サブ plugin | トリガータイミング | 効果 |
|---|---|---|---|
| `git-workflow-guard` | bb-spec-core | PreToolUse(Bash) | `main` / `master` ブランチでの `git commit` をブロック;他の git フロー動作(ブランチ作成 / push / worktree / merge / PR)は通過させ git-workflow 規律とリアルタイム git ステータスを注入 |
| `dep-version-check` | bb-spec-core | PostToolUse(Write\|Edit\|MultiEdit) | 依存ファイル編集後に「公式最新版を先に確認」セルフチェックリマインダを注入し、未承認の新技術は取り消してリストを出し承認を求めるよう促す |
| `background-script-wait` | bb-spec-core | Stop | このセッションで未通知の実行中バックグラウンドコマンドを見つけたとき 1 回だけ通知:Claude はループで待たずにそのままターンを終え、以降この種のスクリプトはスクリプト実行サブエージェントに任せ、常駐サービスは待たない |

### ⚙️ Hook スイッチ早見表

| シナリオ | スイッチ |
|---|---|
| 一時的に main commit を許可 | `bb-spec-core` を一時的に無効化 |
| バックグラウンドスクリプトの通知をスキップ | `bb-spec-core` を一時的に無効化 |

---

## 🛠️ 推奨コンパニオン

### AGENTS.md:プロジェクト制約と調査ルール

`/prd` はプロジェクト全体に効く制約(「ジェネリクス禁止」「SQL の join は 3 テーブルまで」など)をプロジェクトルートの `AGENTS.md` に、特定機能だけの制約を PRD に書き、同じ制約を 2 か所に書くことはない。`AGENTS.md` には「機能・問題の調べ方」の節もある:「システムが今どう動くか」に答えるには必ず先にコードを読み `ファイル:行番号` を示す;「なぜ」を調べるには `git log -L` でその関数を変更した要件を見つけて PRD を読む;PRD とコードが食い違う場合はコードを正とする。Claude Code が読むのは `CLAUDE.md` だけで `AGENTS.md` は直接読まないため、`/prd` はプロジェクトルートの `CLAUDE.md` に `@AGENTS.md` の 1 行を入れてインポートさせる。

### .bb-spec.yaml プロジェクト設定

`/prd`、`/plan` はデフォルトで `.bb-spec/docs/` 配下に出力(`.bb-spec/docs/prd/`、`…/plan/`);ランタイムの一過性成果物(webview スクリーンショット等)は隣接する `.bb-spec/.cache/` へ(自動 gitignore)。プロジェクトルートに `.bb-spec.yaml` を作成して bb-spec ルートディレクトリを上書き可能:

```yaml
base_dir: my/bb  # → my/bb/docs/{prd,plan,test}/ と my/bb/.cache/ ; ./ を指定するとプロジェクトルートに直接配置
```

参考テンプレート:[`.bb-spec.template.yaml`](./.bb-spec.template.yaml)。

---

## 💡 設計の系譜:先行事例と比較

BB-Spec は 3 つの優れたプロジェクトの肩の上に立つ。それぞれが BB-Spec 設計の異なる部分を形作った —— 以下の表でその功績を称え、BB-Spec が何を借用し、そのアイデアをどこまで推し進めたかを示す。

| プロジェクト | 何が最も得意か | BB-Spec が借用し強化した点 |
|---|---|---|
| [**Superpowers**](https://github.com/obra/Superpowers)(obra)—— 完全なコーディングエージェント方法論 | エンドツーエンドのステージ化ワークフロー、サブエージェント駆動開発 + 段階的レビュー、TDD レッド-グリーン-リファクタ、git worktree 隔離、ソクラテス式ブレスト、構成可能なスキルライブラリ | `prd → ship` パイプライン全体の骨格、ロール別サブ Agent 協調、強制 TDD、多段階 / 敵対的レビュー、対話先行の要件明確化 |
| [**ECC**](https://github.com/affaan-m/ECC)(affaan-m)—— エージェントハーネスの「オペレーティングシステム」 | agents / skills / hooks / rules の大規模階層体系、受動 hook の自動強制、インフラとしてのルール、セッション横断記憶持続化 | 階層化された独立インストール可能なサブプラグインスイート、受動 hook による規律強制、エンジニアリング規約をロード可能な制約 skill として沈殿 |
| [**skills**](https://github.com/mattpocock/skills)(mattpocock)——「Skills For Real Engineers」 | 真の失敗モード(要件不整合 / 冗長性 / 品質 / アーキテクチャ)に焦点、意図を整合させる深掘り質問、共有ドメイン言語、ユーザー呼び出し vs モデル呼び出し双形態 skill、垂直スライス | 質疑前置、コーディング前の対話で要件確定、デュアルトリガー skill(slash コマンド + モデル自動トリガー)、情報源を 1 つだけに保つミニマリズム |

---

## 🧪 テスト

```bash
bash tests/validate.sh
```

マルチ plugin 構造を検証:marketplace.json の妥当性と plugin エントリ一貫性(各 `source` は実在し、かつ名前が一致する plugin ディレクトリを指す)、各サブ plugin の plugin.json フィールド、agent frontmatter の完全性(必須フィールド、名前一貫性、有効な agent-type 値、セキュリティベースラインセクション)、skill SKILL.md フォーマット、hooks.json の妥当性とスクリプト存在、個人パス漏洩検出。

CI は PR と main への push で自動実行(`.github/workflows/ci.yml`)。

---

## ⬆️ 13 以前のバージョンからのアップグレード

移行は不要です。プロジェクトの古い `.bb-spec/` ディレクトリは削除しても残しても構いません。アップグレード後はそのまま `/prd` で次の要件を始められます。

古いディレクトリを残す場合(以下の `.bb-spec/docs/` はデフォルトの場所です。`.bb-spec.yaml` で `base_dir` を変えている場合はその設定に読み替えてください):

- 古い `.bb-spec/docs/spec/`、`.bb-spec/docs/prd/.archive/`、`.bb-spec/docs/plan/INDEX.md` は読み込まれず、変更もされません。
- `.bb-spec/docs/prd/GLOSSARY.md` がまだない間は、`/prd` が `.bb-spec/docs/spec/GLOSSARY.md` の用語をそのまま使います。初めて用語を登録するときに表ごと新しい場所へコピーし、古い表はそのまま残します。
- 13 で完了していない plan は続けて実行できないので、`/prd` からやり直してください。不要になったら、`plan/INDEX.md` とそこに登録されたトピックディレクトリを `git rm -r` で削除できます。

導入前に書かれた古いコードは commit に `Requirement:` マーカーがなく、対応する PRD はありません。バグは `/revise` で修正し、あなたが説明する期待動作を基準にします。設計や振る舞いを変える場合は `/prd` で新しい PRD を作ります。

`.bb-spec/` の外に、手動で対応が必要な点が 2 つあります:

1. `bb-spec-product` をインストールしていた場合は、`/plugin uninstall bb-spec-product@0xbb2b` でアンインストールしてください。`/prd` は `bb-spec-workflow` に移りました。
2. 古い `CLAUDE.template.md` を CLAUDE.md(グローバルの `~/.claude/CLAUDE.md` またはプロジェクトルート)にコピーしていた場合は、「任务分流」(タスク振り分け)の 4 番目の `/spec → /plan → /exec` を `/prd` に、3 番目の「有现成 spec/plan/代码可对照」を「有现成 PRD 或代码可对照」に変更してください。

---

## 📜 License

MIT —— 詳細は [LICENSE](./LICENSE) を参照。

<p align="center">
  <sub>Built with ❤️ for the Claude Code community.</sub>
</p>
