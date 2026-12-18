# ai-dev-team

複数の AI セッションを「統括・相談役・専門職（担当）」に分けて、並列で開発を進めるためのスキルです。

## コスト最適化アーキテクチャ（推奨運用）

複数人チームで全員が毎回スキル本体や外部ツール検索を回すと、コンテキストとターン数が膨らみます。
`ai-dev-team` では **スキル本体を「プロジェクト専用キットのジェネレーター」** として使います。

1. **統括（立ち上げ時のみ）**: `ai-dev-team` を使い、`scripts/render-doc.sh init-org` で選んだ 1 方式（`repo` / `obsidian` / `notion`）の確定値だけを焼き込んだ軽量 `docs/team/rules.md` と、プロジェクト内 `scripts/team/` を展開します。
2. **日々の担当セッション（N 人）**: `ai-dev-team` スキル本体は読まず、プロジェクト内の `docs/team/rules.md`（約 25〜30 行・分岐なし）と `scripts/team/` だけを使って作業します。
3. **展開後はプロジェクトの所有物**: プロジェクト側へコピーした `rules.md` や `scripts/team/check-team.sh` には、プロジェクト固有の再発防止チェックや Notion 用の薄い API ラッパーなどを自由に追記して育てられます。

## 含まれるファイル

- [SKILL.md](SKILL.md): AI エージェント向けの常駐コア運用ルール（統括の立ち上げ・運用・方針見直し用）
- [references/org-docs.md](references/org-docs.md): 組織資料の置き場選択（A: リポジトリ / B: Obsidian / C: Notion）、各運用の型、外部正本への移行手順
- [references/integration-and-release.md](references/integration-and-release.md): 統合時の競合対策、リリース・配信チェックリスト
- [templates/first-message.md](templates/first-message.md): 統括から担当へ最初に送る依頼テンプレート
- [templates/recovery-doc.md](templates/recovery-doc.md): 担当の引き継ぎ・転生（再構築）用ドキュメントテンプレート
- [templates/report-format.md](templates/report-format.md): 担当の報告フォーマットと相談役の判定表フォーマット
- [scripts/render-doc.sh](scripts/render-doc.sh): A/B/C 最適化キット展開・テンプレート値埋め込み（Mac/Linux 向け）
- [scripts/check-team.sh](scripts/check-team.sh): 衝突マーカー・組織資料内の秘密情報/直書き UUID・マージ済みブランチの機械点検（Mac/Linux 向け）

## 前提環境と対応方針

- 複数の AI セッション／スレッドを立ち上げ、セッション間でメッセージ送信（例: `send_message`、`t3_thread_send` など）とブランチ／ワークツリー分離ができる環境（Claude Code / T3 Code など）
- 外部正本を使う場合は、Obsidian MCP または Notion MCP / Notion API へのアクセス手段
- **スクリプトの対応 OS**: 同梱の `scripts/*.sh` は **Mac / Linux (`bash`) 中心**です（追加パッケージ不要）。Windows PowerShell 環境でスクリプトを使いたい場合は、取り込み時に自身の判断・環境に合わせて PowerShell 版を作成して利用してください（スキル本文とテンプレート自体は OS 非依存で使えます）。

## 他プロジェクトへの導入手順

1. スキルフォルダ（`ai-dev-team/`）をユーザースキルディレクトリ等へコピーし、スクリプトに実行権限を付与します。

```bash
# 例: ユーザーレベル（Claude Code）
mkdir -p ~/.claude/skills
cp -R skills/ai-dev-team ~/.claude/skills/
chmod +x ~/.claude/skills/ai-dev-team/scripts/*.sh
```

2. [references/org-docs.md](references/org-docs.md) を参考に置き場（A: `repo` / B: `obsidian` / C: `notion`）を選び、対象プロジェクトのルートで `init-org` を実行して最適化キットを展開します。
3. 生成された `docs/team/claude-snippet.md` の内容を、対象プロジェクトの `CLAUDE.md` / `AGENTS.md` に追記します。
4. プロジェクトに必要な相談役の専門領域（体験・設計・セキュリティ・文章品質など）を決め、専用のレビュー用スキルや基準があれば組み込みます。
5. 最初の担当を 3〜5 人立てて `SKILL.md` §3 の流れを 1 周回し、§5 の承認境界をユーザーと合意します。
6. 共通部品・共通テスト・再発防止の自動チェック（`scripts/team/check-team.sh` への追記等）を早い段階で整備します。

## 補助スクリプトの使い方（Mac / Linux）

### 1. プロジェクト最適化キットの展開（`render-doc.sh init-org`）

```bash
# A. リポジトリ内管理（10人以下向け）
bash ~/.claude/skills/ai-dev-team/scripts/render-doc.sh init-org \
  --mode repo --dir docs/team --scripts-dir scripts/team --base main

# B. Obsidian 正本（保管庫 ID・フォルダを rules.md へ確定焼き込み）
bash ~/.claude/skills/ai-dev-team/scripts/render-doc.sh init-org \
  --mode obsidian --dir docs/team --scripts-dir scripts/team --base main \
  --vault-id my-vault --vault-path "PROJECT/04_チーミング"

# C. Notion 正本（親 ID・名簿 ID を rules.md へ確定焼き込み）
bash ~/.claude/skills/ai-dev-team/scripts/render-doc.sh init-org \
  --mode notion --dir docs/team --scripts-dir scripts/team --base main \
  --notion-root "<parent-page-or-db-id>" --notion-roster "<roster-id>"
```

※ 既存ファイルは `--force` を付けない限り上書きされません。スクリプトをコピーしたくない場合は `--no-scripts` を付けます。

### 2. 初回依頼文・復旧用文書の生成（プロジェクト内へ展開後もそのまま利用可能）

```bash
# 担当への初回依頼文を標準出力へ生成
bash scripts/team/render-doc.sh first-message \
  --name 高橋 --role UI担当 --branch feat/ui --base main --org-docs docs/team

# 復旧用文書をファイルへ出力
bash scripts/team/render-doc.sh recovery-doc \
  --name 高橋 --role UI担当 --branch feat/ui --base main \
  --org-docs docs/team --out docs/team/高橋-UI担当.md
```

### 3. 統合前・運用中の機械点検（`check-team.sh`）

```bash
bash scripts/team/check-team.sh --repo . --org-docs docs/team --base main
```

以下を 1 コマンドで確認します。
- 追跡対象ファイルに衝突マーカーが残っていないか
- 組織資料（Markdown）内に秘密情報パターンが混入していないか
- 名簿ファイル以外の組織資料にセッション UUID が直書きされていないか
- `--base` に取り込み済みのローカル作業ブランチ一覧（整理候補）
