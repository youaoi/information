# Agent Skills（導入ガイド）

複数の PC / Mac や異なる AI コーディングエージェント（Claude Code / Antigravity / T3 Code など）で使い回すためのオリジナルスキル集です。

各マルチ環境スキルは「**そのまま動く汎用 `SKILL.md`**」と「**環境別の最適化アダプタ／展開スクリプト**」を同梱しています。取り込み時に利用環境 1 つだけへ最適化して配置すると、不要な分岐を削れてトークン消費と誤動作を大きく抑えられます。

---

## スキル一覧と使い分け

| スキル | 用途・向いている場面 | 詳細ガイド |
|---|---|---|
| [task-orchestrator](task-orchestrator/SKILL.md) | **1 セッション内**の単発〜中規模開発をモデル階層（High / Standard / Fast）と並列サブエージェントで効率化 | [README](task-orchestrator/README.md) |
| [ai-dev-team](ai-dev-team/SKILL.md) | **複数セッション**・長期プロジェクトを役割分担（統括・相談役・専門職）と専用ブランチ＋組織資料（リポジトリ / Obsidian / Notion）で運用 | [README](ai-dev-team/README.md) |
| [dig](dig/SKILL.md) | プラン・設計・技術判断を前提の洗い出しからラウンド制で深掘りし、`docs/dig/` に dig log を残す | [README](dig/README.md) |
| [grill-me](grill-me/SKILL.md) | `dig` の軽量エイリアス（`grill me` 等で起動） | — |
| [ask-decision](ask-decision/SKILL.md) | **推奨（`ask-jev` 後継）**。TypeSafe Jev・Gemini Decision 2・OpenAI GPT Decisions をインストール時に 1 社最小構成で切り替え、分類・採点・真偽判定・方針選択を委譲 | [README](ask-decision/README.md) |
| [ask-jev](ask-jev/SKILL.md) | （互換維持用）TypeSafe Jev 単体版。`ask-decision` 移行後はローカルからの削除を推奨 | [README](ask-jev/README.md) |

> **迷ったときの使い分け**
> - 1 セッション内で調査や定型編集を並列化したい → `task-orchestrator`
> - 複数担当を立てて専用ブランチで継続的に開発したい → `ai-dev-team`
> - 実装前に仕様・設計の穴を質問で詰めたい → `dig`（または `grill-me`）
> - git 操作や方針の迷いに確率付き判定を入れたい → `ask-decision`（Jev / Gemini Decision 2 / GPT Decisions）

---

## 導入ガイド

### Step 1. `skills/` 以下だけを取得する（sparse-checkout）

本リポジトリの `docs/` 配下にはアプリ紹介ページ用の動画・画像が含まれるため、`sparse-checkout` で **`skills/` のみ** を軽量に取得します（Git 2.25+、Mac / Linux / Windows 共通）。

```bash
git clone --filter=blob:none --sparse --depth=1 https://github.com/youaoi/information.git
git -C information sparse-checkout set skills
```

※ 更新時も `git -C information pull` を実行するだけで `skills/` 以下だけが最新化されます。

### Step 2. スキルの配置先を決める

利用しているエージェントに合わせて配置先ディレクトリを選びます（以下では例として `SKILLS_DIR` に設定）。

| 利用環境 | 推奨配置先（ユーザーレベル） | プロジェクト限定で使う場合 |
|---|---|---|
| Claude Code | `~/.claude/skills` | `<project>/.claude/skills` |
| Antigravity / 共通（`.agents`） | `~/.agents/skills` | `<project>/.agents/skills` |
| T3 Code | 利用プロバイダ（Claude / Antigravity 等）の配置先に合わせる | 同上 |

### Step 3. スキルを配置する

#### 方法 A（おすすめ・低コスト）: 環境別に最適化して配置（Mac / Linux）

最初に一式コピーしてスクリプトへ実行権限を付けたあと、`task-orchestrator` と `dig` を使っているエージェント向けに最適化ビルドします。

```bash
SKILLS_DIR="$HOME/.claude/skills"   # Antigravity なら "$HOME/.agents/skills"
mkdir -p "$SKILLS_DIR"

cp -R information/skills/task-orchestrator \
      information/skills/ai-dev-team \
      information/skills/dig \
      information/skills/grill-me \
      "$SKILLS_DIR/"

chmod +x "$SKILLS_DIR/ai-dev-team/scripts/"*.sh \
         "$SKILLS_DIR/task-orchestrator/scripts/"*.sh \
         "$SKILLS_DIR/dig/scripts/"*.sh
```

続けて、利用環境に合わせて最適化ビルドを実行します（`ask-decision` は選んだ 1 プロバイダの最小構成 2 ファイルだけを配置）。

```bash
# Claude Code 向け（dig には allowed-tools も自動付与）
bash information/skills/task-orchestrator/scripts/build-skill.sh \
  --adapter claude-code --out "$SKILLS_DIR/task-orchestrator/SKILL.md" --force
bash information/skills/dig/scripts/build-skill.sh \
  --adapter claude-code --out "$SKILLS_DIR/dig/SKILL.md" --force

# ask-decision（jev / gemini / openai から 1 つを選択して最小構成を配置）
bash information/skills/ask-decision/scripts/build-skill.sh \
  --provider jev --out "$SKILLS_DIR/ask-decision" --force

# 旧 ask-jev を導入済みの場合は、トリガー重複を防ぐため削除を推奨
rm -rf "$SKILLS_DIR/ask-jev"

# Antigravity 向けの場合は --adapter antigravity を指定
# T3 Code（マルチプロバイダ）向け task-orchestrator は --adapter t3-code を指定
```

#### 方法 B: 汎用版のまま一括コピー（Mac / Linux / Windows PowerShell）

ビルドを省いてそのままコピーしても汎用スキルとして動作します。

- **Mac / Linux**: 方法 A の前半（`cp -R` と `chmod +x`）だけ実行します。
- **Windows PowerShell**:

```powershell
git clone --filter=blob:none --sparse --depth=1 https://github.com/youaoi/information.git
git -C information sparse-checkout set skills
$SkillsDir = "$HOME\.claude\skills"
New-Item -ItemType Directory -Force $SkillsDir | Out-Null
foreach ($s in "task-orchestrator","ai-dev-team","dig","grill-me","ask-decision") {
  Copy-Item -Recurse -Force "information\skills\$s" "$SkillsDir\"
}
# 旧 ask-jev を導入済みの場合は削除を推奨
Remove-Item -Recurse -Force "$SkillsDir\ask-jev" -ErrorAction SilentlyContinue
```

> **Windows PowerShell を利用する場合の補足**
> 同梱の補助スクリプト（`scripts/*.sh`）は Mac / Linux (`bash`) 中心です。PowerShell 上でスクリプトを使いたい場合は、取り込み時に自身の判断・環境に合わせて PowerShell 版を作成して利用してください（`ask-decision` の未検証参考スニペットは [ask-jev/README.md](ask-jev/README.md) を参照）。

---

### Step 4. スキル別の初期設定（必要なものだけ）

#### `ask-decision` を使う場合
選択したプロバイダに応じて API キーと許可ホストを設定します（詳細は [ask-decision/README.md](ask-decision/README.md)）。
- **`jev`**: `TYPESAFE_API_KEY`（[TypeSafe Console](https://console.typesafe.ai/keys)）／許可ホスト `api.typesafe.ai`
- **`gemini`**: `GEMINI_API_KEY`（[Google AI Studio](https://aistudio.google.com/apikey)）／許可ホスト `generativelanguage.googleapis.com`
- **`openai`**: `OPENAI_API_KEY`（[OpenAI API Keys](https://platform.openai.com/api-keys)）／許可ホスト `api.openai.com`

```bash
# 例: --provider jev の疎通確認
export TYPESAFE_API_KEY="your_api_key_here"
bash "$SKILLS_DIR/ask-decision/scripts/ask-decision.sh" <<'EOF'
{"model":"jev-latest","state":"接続テスト","questions":{"ok":{"type":"noul","instructions":"正常に解釈できますか？"}}}
EOF
```

#### `ai-dev-team` をプロジェクトへ導入する場合
統括が最初に 1 回だけプロジェクト最適化キットを展開し、**日々の担当セッションはスキル本体ではなく展開先の `docs/team/rules.md`（約 20 行）と `scripts/team/` だけを使う**のが最も低コストです（詳細は [ai-dev-team/README.md](ai-dev-team/README.md)）。

```bash
# A. リポジトリ内管理（10人以下向け）
bash "$SKILLS_DIR/ai-dev-team/scripts/render-doc.sh" init-org \
  --mode repo --dir docs/team --scripts-dir scripts/team --base main

# B. Obsidian 正本
bash "$SKILLS_DIR/ai-dev-team/scripts/render-doc.sh" init-org \
  --mode obsidian --dir docs/team --scripts-dir scripts/team --base main \
  --vault-id "<保管庫ID>" --vault-path "<フォルダ>"

# C. Notion 正本
bash "$SKILLS_DIR/ai-dev-team/scripts/render-doc.sh" init-org \
  --mode notion --dir docs/team --scripts-dir scripts/team --base main \
  --notion-root "<親ページまたはDB ID>" --notion-roster "<名簿ID>"
```

展開後、生成された `docs/team/claude-snippet.md` を対象プロジェクトの `CLAUDE.md` / `AGENTS.md` に追記してください。

---

### Step 5. エージェントを再起動して反映する

配置・ビルド後に利用しているエージェント（Claude Code 等）を再起動すると、新しいスキルが読み込まれます。

---

## アップデート方法

```bash
git -C information pull
```

取得後、Step 3 のコピー（および最適化ビルド）を再実行して反映してください。プロジェクト側へ展開済みの `ai-dev-team` キット（`docs/team/rules.md` や `scripts/team/`）は各プロジェクトの所有物として自律運用する想定のため、必要なときだけ手動で取り込みます。
