# Agent Skills

Shared source for my AI coding agent skills (Claude Code, Antigravity, T3 Code, etc.), so they can be installed on every PC/Mac.

Each multi-environment skill ships a generic `SKILL.md` plus environment-specific `adapters/` or scaffolding scripts. Copying the generic `SKILL.md` works out of the box, and **building/scaffolding an environment-optimized file at install time** removes unused branches for lower token cost and higher accuracy.

| Skill | Purpose | Guide |
|---|---|---|
| [task-orchestrator](task-orchestrator/SKILL.md) | Splits **single-session** work across model tiers (High / Standard / Fast) and parallel subagents; includes adapters for Claude Code, Antigravity, and T3 Code | [README](task-orchestrator/README.md) |
| [ai-dev-team](ai-dev-team/SKILL.md) | **Multi-session** team development guide (coordinator, read-only advisor, specialists) with repository, Obsidian, or Notion org-docs and project-local low-cost kit scaffolding | [README](ai-dev-team/README.md) |
| [dig](dig/SKILL.md) | Interviews the user about a plan or design (risky assumptions, up to 3 questions/round, failure modes, completion checklist) and maintains a dig log in `docs/dig/` | [README](dig/README.md) |
| [grill-me](grill-me/SKILL.md) | Lightweight alias of `dig` (`grill me`, etc.) | — |
| [ask-jev](ask-jev/SKILL.md) | Delegates classification, scoring, boolean checks, and policy choices to TypeSafe Jev (`System One`) with probability thresholds and retry script | [README](ask-jev/README.md) |

## Install (user level, all projects)

### Quick copy (generic)

```bash
git clone https://github.com/youaoi/information.git
mkdir -p ~/.claude/skills
cp -R information/skills/task-orchestrator information/skills/dig information/skills/grill-me information/skills/ai-dev-team information/skills/ask-jev ~/.claude/skills/
chmod +x ~/.claude/skills/ask-jev/scripts/ask-jev.sh \
         ~/.claude/skills/ai-dev-team/scripts/*.sh \
         ~/.claude/skills/task-orchestrator/scripts/*.sh \
         ~/.claude/skills/dig/scripts/*.sh
```

### Optimized install per agent (recommended for lower token cost)

```bash
# Example: optimize task-orchestrator and dig for Claude Code (or use antigravity / t3-code)
bash information/skills/task-orchestrator/scripts/build-skill.sh \
  --adapter claude-code --out ~/.claude/skills/task-orchestrator/SKILL.md --force
bash information/skills/dig/scripts/build-skill.sh \
  --adapter claude-code --out ~/.claude/skills/dig/SKILL.md --force
```

On Windows PowerShell:

```powershell
git clone https://github.com/youaoi/information.git
New-Item -ItemType Directory -Force "$HOME\.claude\skills" | Out-Null
foreach ($s in "task-orchestrator","dig","grill-me","ai-dev-team","ask-jev") { Copy-Item -Recurse -Force "information\skills\$s" "$HOME\.claude\skills\" }
```

## Notes

- **`task-orchestrator` vs `ai-dev-team`**: Use `task-orchestrator` for single-session subagent fan-out; use `ai-dev-team` for multi-session long-running projects with dedicated branches and org docs.
- **`ask-jev`**: Requires `TYPESAFE_API_KEY` (or a proxy network secret for `api.typesafe.ai`). Bundled scripts target Mac/Linux (`bash` + `curl`); on Windows PowerShell, adapt/create scripts for your environment (see [ask-jev/README.md](ask-jev/README.md) for an untested sample).
- **`ai-dev-team`**: Assumes cross-session messaging (and Obsidian MCP or Notion MCP/API when using external org docs). Run `scripts/render-doc.sh init-org` once per project to deploy a lightweight project-local `docs/team/rules.md` + `scripts/team/`.

Update later with `git pull` and copy/rebuild again. Restart your agent to pick up changes.
