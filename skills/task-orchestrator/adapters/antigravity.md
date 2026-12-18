## Agent adapter: Antigravity

- **Tool**: use `invoke_subagent` (runs asynchronously; do not poll—stop calling tools or continue other work until notified).
- **Tier mapping** (set `Model` explicitly when overriding parent):
  - **High**: `Model: "pro"` (or `"inherit"` when the parent is already on a high-tier model).
  - **Standard**: parent session (`"inherit"`).
  - **Fast**: `Model: "flash"` for parallel boilerplate/summaries, `Model: "flash_lite"` for trivial high-volume extraction.
- **Subagent types (`TypeName`)**:
  - Use `TypeName: "research"` (read-only sandbox, no network) for codebase surveys and bulk reading.
  - Use `TypeName: "self"` (or a custom `define_subagent` type) when write/command tools are needed.
- **Workspace isolation**: pass `Workspace: "share"` or `"branch"` for parallel writers that edit or build concurrently; keep `"inherit"` for readers.
