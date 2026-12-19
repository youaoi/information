#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/../../../.." && pwd)"
skills_root="$repo_root/skills"

usage() {
  cat <<'EOF'
Usage: audit-skills.sh [--project] [SKILL_NAME]

Runs mechanical checks across information/skills/ (or .agents/skills/ with --project):
  1. Syntax & executable bit (+x) for scripts/*.sh (bash -n) and scripts/*.py (ast.parse)
  2. Suspected secrets and local home paths (/Users/<user>/, /home/<user>/, C:\Users\<user>\)
  3. Conflict markers and git diff --check
  4. Broken relative Markdown links outside fenced code blocks (requires python3)
  5. SKILL.md line/byte size summary compared with HEAD

Exits 0 if no failures are found, 1 otherwise.
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

if [[ "${1:-}" == "--project" ]]; then
  skills_root="$repo_root/.agents/skills"
  shift
fi

if [[ $# -gt 1 ]]; then
  echo "Error: too many arguments." >&2
  usage >&2
  exit 2
fi

target_skill="${1:-}"
if [[ -n "$target_skill" ]]; then
  target_dir="$skills_root/$target_skill"
  if [[ ! -d "$target_dir" ]]; then
    echo "Error: skill directory not found: $target_dir" >&2
    exit 2
  fi
else
  target_dir="$skills_root"
fi

failed=0

# 1. Shell script syntax & executable permission
sh_count=0
sh_err=0
while IFS= read -r sh_file; do
  sh_count=$((sh_count + 1))
  if ! bash -n "$sh_file" 2>&1; then
    echo "[FAIL] Syntax error: $sh_file" >&2
    sh_err=1
    failed=1
  fi
  if [[ ! -x "$sh_file" ]]; then
    echo "[FAIL] Not executable (+x missing): $sh_file" >&2
    sh_err=1
    failed=1
  fi
done < <(find "$target_dir" -type f -name '*.sh' | sort)
if [[ $sh_err -eq 0 ]]; then
  echo "[OK] Shell scripts ($sh_count checked): syntax and +x OK."
fi

# 1b. Python script syntax & executable permission
py_count=0
py_err=0
while IFS= read -r py_file; do
  py_count=$((py_count + 1))
  if command -v python3 >/dev/null 2>&1; then
    if ! python3 -B -c "import ast, pathlib, sys; ast.parse(pathlib.Path(sys.argv[1]).read_text(encoding='utf-8'), filename=sys.argv[1])" "$py_file" 2>&1; then
      echo "[FAIL] Python syntax error: $py_file" >&2
      py_err=1
      failed=1
    fi
  fi
  if [[ ! -x "$py_file" ]]; then
    echo "[FAIL] Not executable (+x missing): $py_file" >&2
    py_err=1
    failed=1
  fi
done < <(find "$target_dir" -type f -name '*.py' | sort)
if [[ $py_count -gt 0 && $py_err -eq 0 ]]; then
  echo "[OK] Python scripts ($py_count checked): syntax and +x OK."
fi

# 2. Secrets & personal home paths
secret_pattern='BEGIN (RSA|EC|DSA|OPENSSH|PGP|PRIVATE) KEY|ghp_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|sk-[A-Za-z0-9_-]{20,}|AIza[0-9A-Za-z_-]{35}|xox[baprs]-[A-Za-z0-9-]{10,}'
home_path_pattern='(/Users/[A-Za-z0-9._-]+/|/home/[A-Za-z0-9._-]+/|C:\\Users\\[A-Za-z0-9._-]+\\)'

set +e
secret_hits="$(grep -rnE --exclude="audit-skills.sh" "$secret_pattern" "$target_dir" 2>/dev/null)"
home_hits="$(grep -rnE --exclude="audit-skills.sh" "$home_path_pattern" "$target_dir" 2>/dev/null)"
set -e

if [[ -n "$secret_hits" ]]; then
  echo "[FAIL] Suspected secrets found:" >&2
  printf '%s\n' "$secret_hits" >&2
  failed=1
else
  echo "[OK] No suspected secrets found."
fi

if [[ -n "$home_hits" ]]; then
  echo "[FAIL] Personal local home paths found:" >&2
  printf '%s\n' "$home_hits" >&2
  failed=1
else
  echo "[OK] No personal local home paths found."
fi

# 3. Conflict markers & git diff --check
if git -C "$repo_root" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  rel_target="${target_dir#"$repo_root/"}"
  set +e
  conflicts="$(git -C "$repo_root" grep -nI -E '^(<{7} |={7}$|>{7} )' -- "$rel_target" 2>/dev/null)"
  diff_check="$(git -C "$repo_root" diff --check -- "$rel_target" 2>&1)"
  diff_rc=$?
  set -e
  if [[ -n "$conflicts" ]]; then
    echo "[FAIL] Conflict markers found:" >&2
    printf '%s\n' "$conflicts" >&2
    failed=1
  else
    echo "[OK] No conflict markers."
  fi
  if [[ $diff_rc -ne 0 ]]; then
    echo "[FAIL] git diff --check reported issues:" >&2
    printf '%s\n' "$diff_check" >&2
    failed=1
  else
    echo "[OK] git diff --check clean."
  fi
fi

# 4. Relative Markdown link check (outside fenced code blocks)
if command -v python3 >/dev/null 2>&1; then
  if ! python3 - "$target_dir" <<'PY'
import os, re, sys

root = sys.argv[1]
link_re = re.compile(r'!?\[[^\]]*\]\(([^)]+)\)')
broken = []

for dirpath, _, filenames in os.walk(root):
    for fn in sorted(filenames):
        if not fn.endswith(".md"):
            continue
        path = os.path.join(dirpath, fn)
        in_fence = False
        with open(path, encoding="utf-8") as f:
            for lineno, line in enumerate(f, 1):
                stripped = line.lstrip()
                if stripped.startswith("```"):
                    in_fence = not in_fence
                    continue
                if in_fence:
                    continue
                for m in link_re.finditer(line):
                    raw = m.group(1).strip().split()[0]
                    if raw.startswith(("http://", "https://", "mailto:", "#", "file://")):
                        continue
                    if "<" in raw or ">" in raw or raw in ("保存先のパス",):
                        continue
                    clean = raw.split("#", 1)[0]
                    if not clean:
                        continue
                    resolved = os.path.normpath(os.path.join(dirpath, clean))
                    if not os.path.exists(resolved):
                        broken.append(f"{path}:{lineno}: broken link -> {raw}")

if broken:
    print("[FAIL] Broken relative Markdown links:", file=sys.stderr)
    for b in broken:
        print(f"  {b}", file=sys.stderr)
    sys.exit(1)
print("[OK] All relative Markdown links resolved.")
PY
  then
    failed=1
  fi
else
  echo "[SKIP] python3 not found; skipped Markdown link check."
fi

# 5. SKILL.md size summary (vs HEAD)
echo "=== SKILL.md sizes (lines / bytes) ==="
while IFS= read -r skill_md; do
  rel="${skill_md#"$repo_root/"}"
  cur_lines="$(wc -l < "$skill_md" | tr -d ' ')"
  cur_bytes="$(wc -c < "$skill_md" | tr -d ' ')"
  if git -C "$repo_root" cat-file -e "HEAD:$rel" 2>/dev/null; then
    head_bytes="$(git -C "$repo_root" show "HEAD:$rel" | wc -c | tr -d ' ')"
    delta=$((cur_bytes - head_bytes))
    if [[ $delta -gt 0 ]]; then
      delta_str=" (+${delta} B vs HEAD)"
    elif [[ $delta -lt 0 ]]; then
      delta_str=" (${delta} B vs HEAD)"
    else
      delta_str=" (unchanged)"
    fi
  else
    delta_str=" (new)"
  fi
  printf '  %-40s %4s lines / %6s B%s\n' "$rel" "$cur_lines" "$cur_bytes" "$delta_str"
done < <(find "$target_dir" -type f -name 'SKILL.md' | sort)

exit "$failed"
