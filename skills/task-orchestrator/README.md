# task-orchestrator

1 セッション内の開発タスクを **High / Standard / Fast** のモデル階層と並列サブエージェントへ振り分け、コンテキスト消費とコストを抑えるスキルです。

> **使い分け**: 1 セッション内の単発〜中規模タスクは `task-orchestrator`、複数セッション・専用ブランチ・組織資料で長期開発する場合は [ai-dev-team](../ai-dev-team/README.md) を使います。

## 含まれるファイル

- [SKILL.md](SKILL.md): エージェント非依存の汎用コア（英語・トークン最適化済み）
- [adapters/claude-code.md](adapters/claude-code.md): Claude Code（Sonnet / Opus / Haiku、`Agent` ツール）向け最適化差分
- [adapters/antigravity.md](adapters/antigravity.md): Antigravity（`invoke_subagent`、`pro` / `flash` / `flash_lite`）向け最適化差分
- [adapters/t3-code.md](adapters/t3-code.md): T3 Code（ネイティブサブエージェント＋`delegate_task`）向け最適化差分
- [scripts/build-skill.sh](scripts/build-skill.sh): 対象エージェント 1 つだけを焼き込んだ最適化 `SKILL.md` を生成するスクリプト（Mac/Linux 向け）

## 導入手順（最適化インストール推奨）

そのまま `SKILL.md` をコピーしても汎用スキルとして動作しますが、**取り込み時に利用エージェント用アダプタを合成した `SKILL.md` だけ配置すると、不要な分岐を削れて最も低コスト・高精度になります。**

```bash
# 例: Claude Code 向けに最適化して配置
mkdir -p ~/.claude/skills/task-orchestrator
bash skills/task-orchestrator/scripts/build-skill.sh \
  --adapter claude-code \
  --out ~/.claude/skills/task-orchestrator/SKILL.md --force

# 例: Antigravity 向け
bash skills/task-orchestrator/scripts/build-skill.sh \
  --adapter antigravity \
  --out ~/.agents/skills/task-orchestrator/SKILL.md --force

# 例: T3 Code（マルチプロバイダ）向け
bash skills/task-orchestrator/scripts/build-skill.sh \
  --adapter t3-code \
  --out ~/.claude/skills/task-orchestrator/SKILL.md --force
```

※ Windows PowerShell で使いたい場合は、取り込み時に自身の判断で `SKILL.md` と該当 `adapters/*.md` を結合して配置してください。
