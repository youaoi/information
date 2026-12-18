#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: check-team.sh [--repo <path>] [--org-docs <dir>] [--base <branch>] [--no-conflict-check]

Mechanical sanity checks for ai-dev-team workflows:
  1. Conflict markers remaining in tracked files (unless --no-conflict-check)
  2. Suspected secrets in org-docs Markdown files
  3. Suspected hardcoded session UUIDs in org-docs outside roster files
  4. Merged local branches eligible for cleanup (when --base is provided)

Exits with 0 when no issues are found, or 1 when any check fails.
EOF
}

repo="."
org_docs=""
base_branch=""
check_conflicts="1"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --repo) repo="${2:-}"; shift 2 ;;
    --org-docs) org_docs="${2:-}"; shift 2 ;;
    --base) base_branch="${2:-}"; shift 2 ;;
    --no-conflict-check) check_conflicts="0"; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Error: unknown option: $1" >&2; exit 2 ;;
  esac
done

if [[ ! -d "$repo" ]]; then
  echo "Error: repo directory not found: $repo" >&2
  exit 2
fi

if [[ -z "$org_docs" && -d "$repo/docs/team" ]]; then
  org_docs="$repo/docs/team"
fi

failed=0
is_git=0
if git -C "$repo" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  is_git=1
fi

# 1. Conflict markers in tracked files
if [[ "$check_conflicts" == "1" ]]; then
  if [[ "$is_git" == "1" ]]; then
    set +e
    conflicts="$(git -C "$repo" grep -nI -E '^(<{7} |={7}$|>{7} )' 2>/dev/null)"
    grep_status=$?
    set -e
    if [[ $grep_status -eq 0 && -n "$conflicts" ]]; then
      echo "[FAIL] Conflict markers found:" >&2
      echo "$conflicts" >&2
      failed=1
    else
      echo "[OK] No conflict markers in tracked files."
    fi
  else
    echo "[SKIP] Not a git repository; skipped conflict marker check."
  fi
fi

# 2 & 3. Org-docs checks (secrets & hardcoded UUIDs outside roster)
if [[ -n "$org_docs" ]]; then
  if [[ ! -d "$org_docs" ]]; then
    echo "Error: --org-docs directory not found: $org_docs" >&2
    exit 2
  fi

  secret_pattern='BEGIN (RSA|EC|DSA|OPENSSH|PGP|PRIVATE) KEY|ghp_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|sk-[A-Za-z0-9_-]{20,}|AIza[0-9A-Za-z_-]{35}|xox[baprs]-[A-Za-z0-9-]{10,}'
  uuid_pattern='[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}'

  secret_hits=""
  uuid_hits=""
  while IFS= read -r md_file; do
    base_name="$(basename "$md_file")"
    set +e
    s_out="$(grep -nE "$secret_pattern" "$md_file" 2>/dev/null)"
    set -e
    if [[ -n "$s_out" ]]; then
      while IFS= read -r line; do
        secret_hits="${secret_hits}${md_file}:${line}"$'\n'
      done <<< "$s_out"
    fi

    case "$base_name" in
      *roster*|*名簿*) ;;
      *)
        set +e
        u_out="$(grep -nE "$uuid_pattern" "$md_file" 2>/dev/null)"
        set -e
        if [[ -n "$u_out" ]]; then
          while IFS= read -r line; do
            uuid_hits="${uuid_hits}${md_file}:${line}"$'\n'
          done <<< "$u_out"
        fi
        ;;
    esac
  done < <(find "$org_docs" -type f -name '*.md' | sort)

  if [[ -n "$secret_hits" ]]; then
    echo "[FAIL] Suspected secrets in org-docs ($org_docs):" >&2
    printf '%s' "$secret_hits" >&2
    failed=1
  else
    echo "[OK] No suspected secrets in org-docs ($org_docs)."
  fi

  if [[ -n "$uuid_hits" ]]; then
    echo "[FAIL] Suspected hardcoded session UUIDs outside roster files ($org_docs):" >&2
    printf '%s' "$uuid_hits" >&2
    failed=1
  else
    echo "[OK] No hardcoded UUIDs outside roster files ($org_docs)."
  fi
else
  echo "[SKIP] No org-docs directory found/specified."
fi

# 4. Merged branches report (informational)
if [[ -n "$base_branch" ]]; then
  if [[ "$is_git" == "1" ]]; then
    if git -C "$repo" rev-parse --verify "$base_branch" >/dev/null 2>&1; then
      merged="$(git -C "$repo" branch --merged "$base_branch" | sed 's/^[* ]*//' | grep -vE "^(${base_branch}|main|master)$" || true)"
      if [[ -n "$merged" ]]; then
        echo "[INFO] Local branches already merged into '$base_branch' (cleanup candidates):"
        printf '%s\n' "$merged" | sed 's/^/  - /'
      else
        echo "[INFO] No extra local branches merged into '$base_branch'."
      fi
    else
      echo "[WARN] Base branch not found: $base_branch" >&2
    fi
  else
    echo "[SKIP] Not a git repository; skipped merged branch check."
  fi
fi

exit "$failed"
