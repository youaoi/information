#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
skill_dir="$(cd "$script_dir/.." && pwd)"
base_file="$skill_dir/SKILL.md"
providers_dir="$skill_dir/providers"

usage() {
  cat <<'EOF'
Usage: build-skill.sh --provider <jev|gemini|openai> [--out <target-skill-dir>] [--force]

Builds a minimal single-provider ask-decision install:
  - <target-skill-dir>/SKILL.md                (core rules + chosen provider only)
  - <target-skill-dir>/scripts/ask-decision.sh (chosen provider script only)

When --out is omitted, prints the combined SKILL.md to stdout.
EOF
}

provider=""
out_dir=""
force="0"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --provider) provider="${2:-}"; shift 2 ;;
    --out) out_dir="${2:-}"; shift 2 ;;
    --force) force="1"; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Error: unknown option: $1" >&2; exit 2 ;;
  esac
done

if [[ -z "$provider" ]]; then
  echo "Error: --provider is required." >&2
  usage >&2
  exit 2
fi

provider_doc="$providers_dir/$provider.md"
provider_script="$script_dir/ask-$provider.sh"

if [[ ! -f "$provider_doc" || ! -f "$provider_script" ]]; then
  echo "Error: unknown provider '$provider'. Available: jev, gemini, openai" >&2
  exit 2
fi

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT
out_skill="$tmp_dir/SKILL.md"

awk '
  /<!-- provider-hint-start -->/ { skip = 1; next }
  /<!-- provider-hint-end -->/ { skip = 0; next }
  !skip { print }
' "$base_file" > "$out_skill"

printf '\n' >> "$out_skill"
cat "$provider_doc" >> "$out_skill"

if [[ -z "$out_dir" ]]; then
  cat "$out_skill"
  exit 0
fi

dest_skill="$out_dir/SKILL.md"
dest_script="$out_dir/scripts/ask-decision.sh"

for dest in "$dest_skill" "$dest_script"; do
  if [[ -e "$dest" && "$force" != "1" ]]; then
    echo "Error: file already exists (use --force to overwrite): $dest" >&2
    exit 1
  fi
done

mkdir -p "$out_dir/scripts"
cp "$out_skill" "$dest_skill"
cp "$provider_script" "$dest_script"
chmod +x "$dest_script"

echo "Built minimal ask-decision ($provider):"
echo "  $dest_skill"
echo "  $dest_script"
