## Agent adapter: T3 Code (Multi-provider)

- **Native subagent vs `delegate_task`**:
  - Use the native subagent tool when the child stays on your provider, uses a model it offers, and needs no extra settings or worktree isolation.
  - Use `delegate_task` for another provider/model, user-requested settings (`target.options`), background work, or separate checkouts (`isolation: "worktree"`).
- **Capabilities & waiting**:
  - Call `orchestrator_capabilities` once per thread before the first `delegate_task`.
  - Follow a running delegate's `next` instruction; never poll (`task_status`, `sleep`, watchers).
- **Tier mapping**:
  - **High**: delegate to a high-reasoning model (e.g., Opus / Pro) for planning, hard bugs, or final review.
  - **Standard**: parent session for core implementation and integration.
  - **Fast**: native fast-tier subagents (e.g., Haiku / Flash) for bulk reading, boilerplate, and verbose test triage.
