#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
skill_dir="$(cd "$script_dir/.." && pwd)"
base_file="$skill_dir/SKILL.md"
adapters_dir="$skill_dir/adapters"

usage() {
  cat <<'EOF'
Usage: build-skill.sh --adapter <claude-code|antigravity|generic> [--out <file>] [--force]

Builds an agent-optimized dig SKILL.md by combining the generic core with one adapter
(and adding Claude Code's allowed-tools frontmatter when --adapter claude-code).
Writes to stdout when --out is omitted.
EOF
}

adapter=""
out_file=""
force="0"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --adapter) adapter="${2:-}"; shift 2 ;;
    --out) out_file="${2:-}"; shift 2 ;;
    --force) force="1"; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Error: unknown option: $1" >&2; exit 2 ;;
  esac
done

if [[ -z "$adapter" ]]; then
  echo "Error: --adapter is required." >&2
  usage >&2
  exit 2
fi

if [[ "$adapter" != "generic" && ! -f "$adapters_dir/$adapter.md" ]]; then
  echo "Error: unknown adapter '$adapter'. Available: generic, claude-code, antigravity" >&2
  exit 2
fi

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT
out_tmp="$tmp_dir/SKILL.md"

awk -v adapter="$adapter" '
  BEGIN { fm = 0; skip = 0 }
  /^---$/ {
    fm++
    if (fm == 2 && adapter == "claude-code") {
      print "allowed-tools: Edit(docs/dig/**) Write(docs/dig/**)"
    }
    print
    next
  }
  /<!-- adapter-hint-start -->/ { skip = 1; next }
  /<!-- adapter-hint-end -->/ { skip = 0; next }
  !skip { print }
' "$base_file" > "$out_tmp"

if [[ "$adapter" != "generic" ]]; then
  printf '\n' >> "$out_tmp"
  cat "$adapters_dir/$adapter.md" >> "$out_tmp"
fi

if [[ -n "$out_file" ]]; then
  if [[ -e "$out_file" && "$force" != "1" ]]; then
    echo "Error: file already exists (use --force to overwrite): $out_file" >&2
    exit 1
  fi
  mkdir -p "$(dirname "$out_file")"
  cp "$out_tmp" "$out_file"
  echo "Built ($adapter): $out_file"
else
  cat "$out_tmp"
fi
