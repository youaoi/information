## Agent adapter: Claude Code

- **Parent assumption**: main session runs on **Sonnet** (Standard). A running session cannot switch its own model, so spawn an **Opus** subagent when High-tier judgment is needed; do not ask the user to switch models.
- **Tier mapping** (always set `model` explicitly on the `Agent` tool):
  - **High**: `model: "opus"` — `subagent_type: "Plan"` for planning/design, `general-purpose` for hard bugs, read-only `Explore` (or `code-review` skill) for final review.
  - **Standard**: parent session (Sonnet).
  - **Fast**: `model: "haiku"` — `Explore` (Read/Grep/Glob/Bash, no edit tools) for investigation and verbose test/build runs; `general-purpose` only for disjoint file edits.
- **Worktree isolation**: use `isolation: "worktree"` when parallel writers might collide.
- **Scope**: do implementation, investigation, and verification with Claude and its subagents (avoid calling external coding CLIs unless the user explicitly asks).
