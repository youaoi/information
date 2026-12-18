---
name: task-orchestrator
description: Decides how to split single-session development work across model tiers (High / Standard / Fast) and parallel subagents to save context and cost. Use whenever the user gives a non-trivial development task - new implementation, refactoring, bug fix, investigation, verbose test/build runs, or multi-file changes - even if they never mention orchestration or subagents. Typical triggers, in English or Japanese - "implement", "fix", "investigate", "check the impact", "run the tests" (実装して / 直して / 調べて / 影響範囲を見て / テストして).
---

# Task orchestrator

Split single-session development work across model tiers and parallel subagents. Three goals: keep the parent context free of bulk reading, spend high-tier models only where judgment is needed, and run independent work in parallel.
<!-- adapter-hint-start -->
> **Tip (lower cost)**: This generic file works as-is. For lower token cost and exact tool names, build an agent-specific `SKILL.md` with `scripts/build-skill.sh --adapter <claude-code|antigravity|t3-code>` (or read the matching file in `adapters/`).
<!-- adapter-hint-end -->

## 0. Size the task first

A subagent starts with an empty context, so on small work it costs more than it saves. Do these yourself:
- Reading or editing 1-2 known files, anything finished in a few tool calls, simple questions.
- Identical mechanical edits that one shell/script loop can do (header comments, bulk literal replacement). Always inspect the resulting diff yourself.

Delegate only what matches section 2. When unsure, do it yourself.

## 1. Model tiers by phase

| Phase | Tier | Work |
|---|---|---|
| Planning, design, hard bugs, final review | **High** | Ambiguous requirements, trade-offs, cross-component work breakdown, multi-file stateful bugs (or after first hypothesis fails), pre-merge logic/security review |
| Standard implementation, integration | **Standard** (parent) | Implement a settled design, integrate multiple files, merge subagent results |
| Exploration, boilerplate, first-pass triage | **Fast** subagents | Anything matching section 2 |

When calling **High**: pass the goal, absolute target paths, facts already gathered (e.g., Fast-tier findings), and the desired output format (e.g., "chosen option and reason, ordered file changes, risks, within one page"). High returns decisions; you implement them.

Always set the model tier explicitly when the environment supports it so Fast work does not inherit a heavier model.

## 2. Delegate to Fast subagents

1. **Bulk reading / exploration**: search across 3+ files, caller/dependency tracing, impact lists, extracting relevant sections from long logs or specs.
2. **Independent parallel work**: the same mechanical edit across disjoint files, boilerplate generation, per-module docs. Launch **3-5 subagents in parallel** rather than sequentially.
3. **Verbose execution and first-pass triage**: running builds, linters, or test suites that produce long output (e.g., native builds, full test suites) and extracting only failing locations. Ask for facts only ("what failed where"), never fix decisions. Run directly only when output is known to be a few lines.
4. **Structuring / classification**: JSON extraction from unstructured text, diff summaries, fixed-format conversion.

## 3. Never delegate to Fast subagents

Handle these yourself (Standard / High) because judgment quality defines the outcome:
- Architecture decisions and spec interpretation.
- Logic or bug fixes with tightly coupled state across multiple files.
- Final quality/security review of generated code.
- Destructive or externally visible actions: git commit/push, deleting files, sending data to outside services (do these yourself, within user scope).

## 4. Spawning rules

- **Prompt with three elements only** (never pass parent conversation history):
  - Goal: what to find out or build.
  - Target: absolute directory/file paths.
  - Output format: e.g., `file path:line and <=3-line summary, as bullets`.
- **Minimize permissions**: use read-only subagent types for investigation and test triage; grant write tools only for edits.
- **No concurrent writes to the same file**: parallelize only disjoint files; otherwise isolate worktrees or run sequentially.
- **Verify leads**: before editing based on a Fast subagent report, read the cited lines yourself.

## 5. Standard flow

1. **Parallel investigation**: Fast subagents survey relevant files, patterns, and dependencies.
2. **Plan**: turn findings into an implementation plan split into parallelizable units (escalate to High when section 1 criteria apply).
3. **Split implementation**: Fast subagents handle independent boilerplate; you write core logic and integrate.
4. **Verify and finish**: Fast subagents run verbose tests/builds/lint and report failures; you fix them. For large or wide-impact changes, request a High-tier diff review before finishing.

Project working rules (`AGENTS.md`, `CLAUDE.md`, etc.) always take priority; include any required constraint in the subagent prompt in one line.

## 6. Reporting

Briefly state in the completion report what went to which tier and what you verified yourself. If tests failed, include the failing output.
