#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
parent_dir="$(cd "$script_dir/.." && pwd)"

resolve_templates_dir() {
  local explicit="${1:-}"
  if [[ -n "$explicit" ]]; then
    printf '%s\n' "$explicit"
    return 0
  fi
  if [[ -n "${AI_DEV_TEAM_TEMPLATES_DIR:-}" ]]; then
    printf '%s\n' "$AI_DEV_TEAM_TEMPLATES_DIR"
    return 0
  fi
  if [[ -d "$parent_dir/templates" ]]; then
    printf '%s\n' "$parent_dir/templates"
    return 0
  fi
  if [[ -d "$parent_dir/../docs/team/templates" ]]; then
    (cd "$parent_dir/../docs/team/templates" && pwd)
    return 0
  fi
  if [[ -d "./docs/team/templates" ]]; then
    (cd "./docs/team/templates" && pwd)
    return 0
  fi
  return 1
}

usage() {
  cat <<'EOF'
Usage:
  render-doc.sh init-org --mode <repo|obsidian|notion> [options]
    --dir <path>           Org-docs / rules directory (default: docs/team)
    --scripts-dir <path>   Project scripts directory to copy helpers into (default: scripts/team)
    --base <branch>        Integration branch name baked into rules.md (default: main)
    --vault-id <id>        Obsidian vault ID (mode=obsidian, optional)
    --vault-path <path>    Obsidian org-docs folder (mode=obsidian, required)
    --notion-root <id>     Notion root page/DB ID (mode=notion, required)
    --notion-roster <id>   Notion roster page/DB ID (mode=notion, optional)
    --no-scripts           Do not copy helper scripts into --scripts-dir
    --templates-dir <path> Override templates directory
    --force                Overwrite existing files

  render-doc.sh first-message --name <姓> --role <役割> --branch <作業ブランチ> [--base <統合ブランチ>] [--org-docs <置き場>] [--templates-dir <path>] [--out <ファイル>] [--force]
  render-doc.sh recovery-doc  --name <姓> --role <役割> --branch <作業ブランチ> [--base <統合ブランチ>] [--org-docs <置き場>] [--date <YYYY-MM-DD>] [--templates-dir <path>] [--out <ファイル>] [--force]

Generates project-optimized low-cost kits or filled templates for ai-dev-team.
Existing output files are not overwritten unless --force is passed.
EOF
}

replace_literal() {
  local key="$1"
  local val="$2"
  local file="$3"
  local tmp_out="$4"
  KEY="$key" VAL="$val" awk '
    BEGIN { k = ENVIRON["KEY"]; v = ENVIRON["VAL"]; kl = length(k) }
    {
      line = $0
      out = ""
      while ((idx = index(line, k)) > 0) {
        out = out substr(line, 1, idx - 1) v
        line = substr(line, idx + kl)
      }
      print out line
    }
  ' "$file" > "$tmp_out"
  mv "$tmp_out" "$file"
}

write_file_safe() {
  local src="$1"
  local dest="$2"
  local force="$3"
  local exec_flag="${4:-0}"
  if [[ -e "$dest" && "$force" != "1" ]]; then
    echo "Error: file already exists (use --force to overwrite): $dest" >&2
    exit 1
  fi
  mkdir -p "$(dirname "$dest")"
  cp "$src" "$dest"
  if [[ "$exec_flag" == "1" ]]; then
    chmod +x "$dest"
  fi
  echo "Created: $dest"
}

cmd="${1:-}"
if [[ -z "$cmd" || "$cmd" == "-h" || "$cmd" == "--help" ]]; then
  usage
  exit 0
fi
shift

case "$cmd" in
  first-message|recovery-doc)
    name=""
    role=""
    branch=""
    base="main"
    org_docs=""
    doc_date="$(date +%Y-%m-%d)"
    templates_opt=""
    out_file=""
    force="0"

    while [[ $# -gt 0 ]]; do
      case "$1" in
        --name) name="${2:-}"; shift 2 ;;
        --role) role="${2:-}"; shift 2 ;;
        --branch) branch="${2:-}"; shift 2 ;;
        --base) base="${2:-}"; shift 2 ;;
        --org-docs) org_docs="${2:-}"; shift 2 ;;
        --date) doc_date="${2:-}"; shift 2 ;;
        --templates-dir) templates_opt="${2:-}"; shift 2 ;;
        --out) out_file="${2:-}"; shift 2 ;;
        --force) force="1"; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Error: unknown option: $1" >&2; exit 2 ;;
      esac
    done

    if [[ -z "$name" || -z "$role" || -z "$branch" ]]; then
      echo "Error: --name, --role, and --branch are required." >&2
      exit 2
    fi

    templates_dir="$(resolve_templates_dir "$templates_opt" || true)"
    if [[ -z "$templates_dir" || ! -f "$templates_dir/$cmd.md" ]]; then
      echo "Error: template '$cmd.md' not found. Pass --templates-dir <path>." >&2
      exit 1
    fi

    tmp_dir="$(mktemp -d)"
    trap 'rm -rf "$tmp_dir"' EXIT
    work="$tmp_dir/out.md"
    cp "$templates_dir/$cmd.md" "$work"

    replace_literal "<姓>" "$name" "$work" "$tmp_dir/next.md"
    replace_literal "<役割>" "$role" "$work" "$tmp_dir/next.md"
    replace_literal "<作業ブランチ>" "$branch" "$work" "$tmp_dir/next.md"
    replace_literal "<統合ブランチ>" "$base" "$work" "$tmp_dir/next.md"
    if [[ "$cmd" == "recovery-doc" ]]; then
      replace_literal "<YYYY-MM-DD>" "$doc_date" "$work" "$tmp_dir/next.md"
    fi
    if [[ -n "$org_docs" ]]; then
      replace_literal "<組織資料の置き場>" "$org_docs" "$work" "$tmp_dir/next.md"
      replace_literal "<組織資料>" "$org_docs" "$work" "$tmp_dir/next.md"
    fi

    if [[ -n "$out_file" ]]; then
      write_file_safe "$work" "$out_file" "$force"
    else
      cat "$work"
    fi
    ;;

  init-org)
    mode=""
    out_dir="docs/team"
    scripts_dir="scripts/team"
    base="main"
    vault_id="<保管庫ID>"
    vault_path=""
    notion_root=""
    notion_roster="<名簿ID>"
    copy_scripts="1"
    templates_opt=""
    force="0"

    while [[ $# -gt 0 ]]; do
      case "$1" in
        --mode) mode="${2:-}"; shift 2 ;;
        --dir) out_dir="${2:-}"; shift 2 ;;
        --scripts-dir) scripts_dir="${2:-}"; shift 2 ;;
        --base) base="${2:-}"; shift 2 ;;
        --vault-id) vault_id="${2:-}"; shift 2 ;;
        --vault-path) vault_path="${2:-}"; shift 2 ;;
        --notion-root) notion_root="${2:-}"; shift 2 ;;
        --notion-roster) notion_roster="${2:-}"; shift 2 ;;
        --no-scripts) copy_scripts="0"; shift ;;
        --templates-dir) templates_opt="${2:-}"; shift 2 ;;
        --force) force="1"; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Error: unknown option: $1" >&2; exit 2 ;;
      esac
    done

    if [[ "$mode" != "repo" && "$mode" != "obsidian" && "$mode" != "notion" ]]; then
      echo "Error: --mode must be 'repo', 'obsidian', or 'notion'." >&2
      exit 2
    fi
    if [[ "$mode" == "obsidian" && -z "$vault_path" ]]; then
      echo "Error: --vault-path is required when --mode obsidian." >&2
      exit 2
    fi
    if [[ "$mode" == "notion" && -z "$notion_root" ]]; then
      echo "Error: --notion-root is required when --mode notion." >&2
      exit 2
    fi

    templates_dir="$(resolve_templates_dir "$templates_opt" || true)"
    if [[ -z "$templates_dir" || ! -d "$templates_dir" ]]; then
      echo "Error: templates directory not found. Pass --templates-dir <path>." >&2
      exit 1
    fi

    tmp_dir="$(mktemp -d)"
    trap 'rm -rf "$tmp_dir"' EXIT

    check_cmd="bash $scripts_dir/check-team.sh --repo . --base $base"
    if [[ "$mode" == "repo" ]]; then
      check_cmd="bash $scripts_dir/check-team.sh --repo . --org-docs $out_dir --base $base"
    fi
    if [[ "$copy_scripts" != "1" ]]; then
      check_cmd="bash <ai-dev-team>/scripts/check-team.sh --repo . --base $base"
    fi

    # Build mode-specific optimized rules.md (zero unused-mode branches)
    if [[ "$mode" == "repo" ]]; then
      cat <<EOF > "$tmp_dir/rules.md"
<!-- Generated by ai-dev-team (mode: repo). Customize freely for this project. -->
# チーム運用ルール（プロジェクト最適化版）

各担当はこの文書だけを参照して作業する（汎用 \`ai-dev-team\` スキル本体は不要）。

## 確定設定
- **統合ブランチ**: \`$base\`（作業開始時に最新を取り込む）
- **組織資料の正本**: \`$out_dir/\`（リポジトリ内）
- **名簿**: \`$out_dir/team-roster.md\`（統括のみ更新。最新セッション ID は必ずここから引く）
- **復旧用文書**: \`$out_dir/<姓>-<役割>.md\`（本人が更新。セッション ID 直書き禁止）
- **テンプレート**: \`$out_dir/templates/\`
- **統合前チェック**: \`$check_cmd\`

## 連絡・作業の規律
1. **着任**: 作業開始前に統括（名簿参照）へメッセージ送信で「\`<姓>\` 着任（ID: \`<自分のID>\`）」を送る。
2. **報告**: 区切り・完了ごとに \`$out_dir/templates/report-format.md\` 形式で必ずメッセージ送信＋通常出力にも要点を残す（長文はファイルパスのみ送信）。
3. **ブランチ・ワークツリー**: 1 担当＝1 専用ブランチ（\`$base\`・\`main\`・他人ブランチへの push と force push 禁止）。共有ファイルは最小編集。作業ディレクトリ外への \`git worktree add\` 移動禁止。
4. **品質・テスト**: 自領域テストは失敗 0 で報告。未確認事項（実機・本番等）は必ず「未確認」と明記する。相談役レビュー対象は実装前後に相談する。
5. **承認境界・禁止事項**: 通常の設計・実装は統括承認。課金/費用・外部公開/タグ（毎回承認）・安全/法務・方向性大変更・秘密情報・不可逆削除のみユーザー承認必須。**秘密情報（鍵・トークン・パスワード）はリポジトリ・資料・チャットに一切書かない。**
EOF

      cat <<EOF > "$tmp_dir/team-roster.md"
# セッション名簿

> 統括のみが更新する。セッション作成・復旧の直後に最新 ID を反映する。

| 姓・役割 | 最新セッション ID | 作業ブランチ | 状態 | 復旧用文書 |
|---|---|---|---|---|
| 統括 | \`<ID>\` | \`$base\` | 稼働中 | \`統括-引き継ぎ.md\` |
| \`<姓> <役割>\` | \`<ID>\` | \`<作業ブランチ>\` | 稼働中 | \`<姓>-<役割>.md\` |
EOF

      cat <<EOF > "$tmp_dir/claude-snippet.md"
## チーム開発運用
- 組織資料の正本: \`$out_dir/\`（名簿: \`$out_dir/team-roster.md\`）
- 各担当の必読ルール: \`$out_dir/rules.md\`（担当は \`ai-dev-team\` スキル本体ではなくこれだけ読む）
- 統合前・運用点検: \`$check_cmd\`
EOF

    elif [[ "$mode" == "obsidian" ]]; then
      cat <<EOF > "$tmp_dir/rules.md"
<!-- Generated by ai-dev-team (mode: obsidian). Customize freely for this project. -->
# チーム運用ルール（プロジェクト最適化版・Obsidian 正本）

各担当はこの文書だけを参照して作業する（汎用 \`ai-dev-team\` スキル本体は不要）。

## 確定設定（探索不要・直接参照）
- **統合ブランチ**: \`$base\`（作業開始時に最新を取り込む）
- **Obsidian 保管庫 ID**: \`$vault_id\`
- **組織資料フォルダ**: \`$vault_path/\`（正本。リポジトリ側へ組織資料を追記しない）
- **名簿・組織図**: \`$vault_path/名簿/\`（統括のみ編集。最新セッション ID は必ずここから引く）
- **復旧用文書**: \`$vault_path/復旧資料/<姓>-<役割>.md\`（本人が更新し統括へ連絡。ID 直書き禁止）
- **編集安全策**: 必ず \`read_note\` で \`etag\` を取得し \`edit_note\` の \`if_match\` に渡す。他人のノート削除・全文上書き禁止。
- **統合前チェック**: \`$check_cmd\`

## 連絡・作業の規律
1. **着任**: 作業開始前に統括（名簿参照）へメッセージ送信で「\`<姓>\` 着任（ID: \`<自分のID>\`）」を送る。
2. **報告**: 区切り・完了ごとに \`$out_dir/templates/report-format.md\` 形式で必ずメッセージ送信＋通常出力にも要点を残す（長文はファイルパスのみ送信）。
3. **ブランチ・ワークツリー**: 1 担当＝1 専用ブランチ（\`$base\`・\`main\`・他人ブランチへの push と force push 禁止）。共有ファイルは最小編集。作業ディレクトリ外への \`git worktree add\` 移動禁止。
4. **品質・テスト**: 自領域テストは失敗 0 で報告。未確認事項（実機・本番等）は必ず「未確認」と明記する。相談役レビュー対象は実装前後に相談する。
5. **承認境界・禁止事項**: 通常の設計・実装は統括承認。課金/費用・外部公開/タグ（毎回承認）・安全/法務・方向性大変更・秘密情報・不可逆削除のみユーザー承認必須。**秘密情報（鍵・トークン・パスワード）はリポジトリ・Obsidian・チャットに一切書かない。**
EOF

      cat <<EOF > "$tmp_dir/README.md"
# 組織資料の置き場（Obsidian 正本）

本プロジェクトの組織資料（運用ルール・名簿・組織図・復旧用文書・統括の引き継ぎ）の正本は **Obsidian 保管庫** に置いています。リポジトリ側へ組織資料を追記・二重管理しないでください。

- 保管庫 ID: \`$vault_id\`
- 正本フォルダ: \`$vault_path/\`
- 名簿・組織図: \`$vault_path/名簿/\`（統括のみ編集）
- 復旧用文書: \`$vault_path/復旧資料/<姓>-<役割>.md\`（各担当が更新し統括へ連絡）
- 担当向け軽量ルール: [rules.md](rules.md)

※ 設計・仕様・計画・課題表・テスト等のプロダクト文書は引き続き本リポジトリで管理します。
EOF

      cat <<EOF > "$tmp_dir/claude-snippet.md"
## チーム開発運用
- 組織資料の正本: Obsidian 保管庫 \`$vault_id\` / \`$vault_path/\`（案内: \`$out_dir/README.md\`。リポジトリへ二重管理しない）
- 各担当の必読ルール: \`$out_dir/rules.md\`（担当は \`ai-dev-team\` スキル本体ではなくこれだけ読む）
- 統合前・運用点検: \`$check_cmd\`
EOF

    else
      # mode == notion
      cat <<EOF > "$tmp_dir/rules.md"
<!-- Generated by ai-dev-team (mode: notion). Customize freely for this project. -->
# チーム運用ルール（プロジェクト最適化版・Notion 正本）

各担当はこの文書だけを参照して作業する（汎用 \`ai-dev-team\` スキル本体は不要）。

## 確定設定（探索不要・直接参照）
- **統合ブランチ**: \`$base\`（作業開始時に最新を取り込む）
- **Notion 親ページ / DB ID**: \`$notion_root\`（正本。リポジトリ側へ組織資料を追記しない）
- **Notion 名簿 ID**: \`$notion_roster\`（統括のみ編集。最新セッション ID は必ずここから引く）
- **復旧用ページ**: 親配下の \`<姓>-<役割>\`（本人が自分のページのみ更新し統括へ連絡。ID 直書き禁止・他人ページ編集禁止）
- **連携コスト削減**: 毎回の検索呼び出しを避け、上記 ID を直接参照する。Notion MCP が重い場合は \`$scripts_dir/\` に \`NOTION_API_KEY\`（環境変数）を使う薄い API スクリプトを置いて置き換え可能。
- **統合前チェック**: \`$check_cmd\`

## 連絡・作業の規律
1. **着任**: 作業開始前に統括（名簿参照）へメッセージ送信で「\`<姓>\` 着任（ID: \`<自分のID>\`）」を送る。
2. **報告**: 区切り・完了ごとに \`$out_dir/templates/report-format.md\` 形式で必ずメッセージ送信＋通常出力にも要点を残す（長文はファイルパスのみ送信）。
3. **ブランチ・ワークツリー**: 1 担当＝1 専用ブランチ（\`$base\`・\`main\`・他人ブランチへの push と force push 禁止）。共有ファイルは最小編集。作業ディレクトリ外への \`git worktree add\` 移動禁止。
4. **品質・テスト**: 自領域テストは失敗 0 で報告。未確認事項（実機・本番等）は必ず「未確認」と明記する。相談役レビュー対象は実装前後に相談する。
5. **承認境界・禁止事項**: 通常の設計・実装は統括承認。課金/費用・外部公開/タグ（毎回承認）・安全/法務・方向性大変更・秘密情報・不可逆削除のみユーザー承認必須。**秘密情報（鍵・トークン・パスワード）はリポジトリ・Notion・チャットに一切書かない。**
EOF

      cat <<EOF > "$tmp_dir/README.md"
# 組織資料の置き場（Notion 正本）

本プロジェクトの組織資料（運用ルール・名簿・組織図・復旧用文書・統括の引き継ぎ）の正本は **Notion** に置いています。リポジトリ側へ組織資料を追記・二重管理しないでください。

- Notion 親ページ / DB ID: \`$notion_root\`
- Notion 名簿 ID: \`$notion_roster\`（統括のみ編集）
- 復旧用ページ: 親配下の \`<姓>-<役割>\`（各担当が自分のページを更新し統括へ連絡）
- 担当向け軽量ルール: [rules.md](rules.md)

※ 設計・仕様・計画・課題表・テスト等のプロダクト文書は引き続き本リポジトリで管理します。
EOF

      cat <<EOF > "$tmp_dir/claude-snippet.md"
## チーム開発運用
- 組織資料の正本: Notion（親 ID: \`$notion_root\` / 名簿 ID: \`$notion_roster\`、案内: \`$out_dir/README.md\`。リポジトリへ二重管理しない）
- 各担当の必読ルール: \`$out_dir/rules.md\`（担当は \`ai-dev-team\` スキル本体ではなくこれだけ読む）
- 統合前・運用点検: \`$check_cmd\`
EOF
    fi

    write_file_safe "$tmp_dir/rules.md" "$out_dir/rules.md" "$force"
    write_file_safe "$tmp_dir/claude-snippet.md" "$out_dir/claude-snippet.md" "$force"
    if [[ "$mode" == "repo" ]]; then
      write_file_safe "$tmp_dir/team-roster.md" "$out_dir/team-roster.md" "$force"
    else
      write_file_safe "$tmp_dir/README.md" "$out_dir/README.md" "$force"
    fi

    for f in first-message.md recovery-doc.md report-format.md; do
      write_file_safe "$templates_dir/$f" "$out_dir/templates/$f" "$force"
    done

    if [[ "$copy_scripts" == "1" ]]; then
      for s in render-doc.sh check-team.sh; do
        if [[ -f "$script_dir/$s" ]]; then
          write_file_safe "$script_dir/$s" "$scripts_dir/$s" "$force" 1
        fi
      done
    fi

    echo "Next: paste $out_dir/claude-snippet.md into your CLAUDE.md / AGENTS.md (then delete the snippet file if unneeded)."
    ;;

  *)
    echo "Error: unknown command: $cmd" >&2
    usage >&2
    exit 2
    ;;
esac
