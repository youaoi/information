# Claude Skills

Shared source for my Claude Code skills, so they can be installed on every PC/Mac.

| Skill | Purpose |
|---|---|
| [task-orchestrator](task-orchestrator/SKILL.md) | Splits development work across Opus / Sonnet / Haiku and runs Haiku subagents in parallel |
| [dig](dig/SKILL.md) | Interviews me about a plan or design until we share an understanding: maps risky assumptions first, then asks up to 3 questions per round in Claude Code's question dialog (recommended option first, with pros and cons), checks failure modes and a completion checklist, and keeps a dig log in `docs/dig/` (based on [ryonakae/dotfiles](https://github.com/ryonakae/dotfiles/tree/master/config/.agents/skills/dig), with extra trigger phrases; also inspired by [fumiya-kume/claude-code](https://github.com/fumiya-kume/claude-code/tree/master/dig)) |
| [grill-me](grill-me/SKILL.md) | Alias of `dig`; also triggered by phrases like "ask me if anything is unclear" |
| [ai-dev-team](ai-dev-team/SKILL.md) | Multi-session team development guide separating coordinator, advisor (read-only), and specialists across branches/worktrees, supporting repository, Obsidian, or Notion org-docs with project-local low-cost kit scaffolding ([Setup guide](ai-dev-team/README.md)) |
| [ask-jev](ask-jev/SKILL.md) | Delegates classification, scoring, boolean checks, and policy choices to TypeSafe Jev (`System One`) with probability thresholds and retry script ([Install manual](ask-jev/README.md)) |

## Install (user level, all projects)

```bash
git clone https://github.com/youaoi/information.git
mkdir -p ~/.claude/skills
cp -R information/skills/task-orchestrator information/skills/dig information/skills/grill-me information/skills/ai-dev-team information/skills/ask-jev ~/.claude/skills/
chmod +x ~/.claude/skills/ask-jev/scripts/ask-jev.sh ~/.claude/skills/ai-dev-team/scripts/*.sh
```

On Windows PowerShell:

```powershell
git clone https://github.com/youaoi/information.git
New-Item -ItemType Directory -Force "$HOME\.claude\skills" | Out-Null
foreach ($s in "task-orchestrator","dig","grill-me","ai-dev-team","ask-jev") { Copy-Item -Recurse -Force "information\skills\$s" "$HOME\.claude\skills\" }
```

Note on `ask-jev` & `ai-dev-team`:
- `ask-jev` requires `TYPESAFE_API_KEY` (or a proxy network secret for `api.typesafe.ai`). Its bundled script targets Mac/Linux (`bash` + `curl`); if you use it on Windows PowerShell, create/adapt a PowerShell wrapper for your environment (see [ask-jev/README.md](ask-jev/README.md) for an untested sample).
- `ai-dev-team` assumes an environment that supports multiple sessions with cross-session messaging (and Obsidian MCP or Notion MCP/API if managing org docs externally). Its optional helper scripts (`scripts/*.sh`) target Mac/Linux and can scaffold a project-local optimized kit (`docs/team/rules.md` + `scripts/team/`); adapt them for PowerShell if needed (see [ai-dev-team/README.md](ai-dev-team/README.md)).

Update later with `git pull` and copy again. Restart Claude Code to pick up changes.
