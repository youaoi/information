# dig

プラン・設計・技術的意思決定について、前提の洗い出しからラウンド制の深掘り・壊れ方の確認・完了チェック・次の作業一覧までを対話で詰め、結果を `docs/dig/` の dig log に残すスキルです。

## 含まれるファイル

- [SKILL.md](SKILL.md): エージェント非依存の汎用コア（日本語）
- [templates/dig-log.md](templates/dig-log.md): dig log の書式テンプレート（開始時・更新時のみ参照）
- [templates/summary.md](templates/summary.md): 終了時報告のテンプレート（終了時のみ参照）
- [adapters/claude-code.md](adapters/claude-code.md): Claude Code（`AskUserQuestion` + `allowed-tools`）向け最適化差分
- [adapters/antigravity.md](adapters/antigravity.md): Antigravity（`ask_question`）向け最適化差分
- [scripts/build-skill.sh](scripts/build-skill.sh): 対象エージェント 1 つ向けに最適化した `SKILL.md` を生成するスクリプト（Mac/Linux 向け）

## 導入手順（最適化インストール推奨）

そのままフォルダごとコピーしても汎用スキルとして動作しますが、**取り込み時に利用エージェント用アダプタを焼き込んだ `SKILL.md` と `templates/` を配置すると、不要なツール表記が減り低コスト・高精度になります**（`claude-code` アダプタ選択時は `allowed-tools: Edit(docs/dig/**) Write(docs/dig/**)` もフロントマターへ自動付与されます）。

```bash
# 例: Claude Code 向けに最適化して配置
mkdir -p ~/.claude/skills/dig
cp -R skills/dig/templates ~/.claude/skills/dig/
bash skills/dig/scripts/build-skill.sh \
  --adapter claude-code \
  --out ~/.claude/skills/dig/SKILL.md --force

# 例: Antigravity 向け
mkdir -p ~/.agents/skills/dig
cp -R skills/dig/templates ~/.agents/skills/dig/
bash skills/dig/scripts/build-skill.sh \
  --adapter antigravity \
  --out ~/.agents/skills/dig/SKILL.md --force
```

※ Windows PowerShell で使いたい場合は、取り込み時に自身の判断で `SKILL.md` と該当 `adapters/*.md` を結合し、`templates/` とあわせて配置してください。

## クレジット・参考

- Based on [ryonakae/dotfiles (`dig`)](https://github.com/ryonakae/dotfiles/tree/master/config/.agents/skills/dig)
- Also inspired by [fumiya-kume/claude-code (`dig`)](https://github.com/fumiya-kume/claude-code/tree/master/dig)
