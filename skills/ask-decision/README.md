# ask-decision

**TypeSafe Jev**・**Google Gemini Decision 2**・**OpenAI GPT Decisions** のいずれかに、分類・採点・真偽判定・方針選択などの判断を委ねるスキルです（[ask-jev](../ask-jev/README.md) の後継版）。

インストール時に **利用する 1 プロバイダだけ** を焼き込むことで、配置先には **`SKILL.md`（約 35 行・英語）と `scripts/ask-decision.sh` の 2 ファイルだけ** の最小構成で導入できます。

> [!IMPORTANT]
> **`ask-jev` を導入済みの方へ（削除推奨）**
> `ask-decision` は `ask-jev` の完全上位互換（`--provider jev` で Jev を利用可能）であり、トリガーフレーズも重複します。移行後は重複読み込みを防ぐため、ローカルの旧 `ask-jev` を削除することを強くおすすめします。
> ```bash
> rm -rf ~/.claude/skills/ask-jev   # ~/.agents/skills/ask-jev 等を使っている場合はそちらも削除
> ```

---

## 対応プロバイダ比較

| `--provider` | サービス / モデル | 環境変数 | 許可ホスト | 質問型 |
|---|---|---|---|---|
| `jev` | TypeSafe System One (`jev-latest`) | `TYPESAFE_API_KEY` | `api.typesafe.ai` | `noul` / `choice` / `score`（`questions` オブジェクト） |
| `gemini` | Google Gemini Decision 2 (`gemini-decision-2`) | `GEMINI_API_KEY` | `generativelanguage.googleapis.com` | `noul` / `choice` / `score`（`questions` オブジェクト） |
| `openai` | OpenAI GPT Decisions (`gpt-6-luna`) | `OPENAI_API_KEY` | `api.openai.com` | `predicate` / `choice` / `score`（`questions` 配列） |

※ 検証状況: `jev` は本番 API 疎通確認済みです。`gemini`・`openai` は公式仕様に基づき実装しローカル HTTP モックで動作確認済みですが、本番 API への実疎通は未検証です（初回導入時に下記の動作確認コマンドで疎通をお試しください）。

---

## 含まれるファイル（リポジトリ側）

- [SKILL.md](SKILL.md): 3 社共通の判断ルール（英語・最小トークン）
- [providers/jev.md](providers/jev.md) / [providers/gemini.md](providers/gemini.md) / [providers/openai.md](providers/openai.md): プロバイダ別の最小スキーマ・呼び出し仕様
- [scripts/build-skill.sh](scripts/build-skill.sh): 1 プロバイダ最小構成のビルダー（Mac / Linux 向け）
- [scripts/ask-jev.sh](scripts/ask-jev.sh) / [scripts/ask-gemini.sh](scripts/ask-gemini.sh) / [scripts/ask-openai.sh](scripts/ask-openai.sh): 各社専用の実行スクリプト（`bash` + `curl` のみ、自動リトライ付き）

---

## インストール手順（Mac / Linux・最小構成推奨）

`build-skill.sh` でプロバイダを 1 つ指定すると、対象ディレクトリへ `SKILL.md` と `scripts/ask-decision.sh` の **2 ファイルだけ** が配置されます。

```bash
SKILLS_DIR="$HOME/.claude/skills"   # Antigravity 等なら "$HOME/.agents/skills"

# いずれか 1 つを選んで実行（jev / gemini / openai）
bash information/skills/ask-decision/scripts/build-skill.sh \
  --provider jev --out "$SKILLS_DIR/ask-decision" --force

# Gemini Decision 2 に切り替える場合
bash information/skills/ask-decision/scripts/build-skill.sh \
  --provider gemini --out "$SKILLS_DIR/ask-decision" --force

# OpenAI GPT Decisions に切り替える場合
bash information/skills/ask-decision/scripts/build-skill.sh \
  --provider openai --out "$SKILLS_DIR/ask-decision" --force

# 旧 ask-jev が入っていれば削除を推奨
rm -rf "$SKILLS_DIR/ask-jev"
```

---

## 事前設定（API キー・ネットワーク）と動作確認

### 1. TypeSafe Jev (`--provider jev`)
- キー発行: https://console.typesafe.ai/keys / 仕様: https://docs.typesafe.ai/llms.txt
- ローカル: `export TYPESAFE_API_KEY="your_key"`（クラウドは `api.typesafe.ai` の network secret と許可ホスト設定）
```bash
bash "$SKILLS_DIR/ask-decision/scripts/ask-decision.sh" <<'EOF'
{"model":"jev-latest","state":"接続テスト","questions":{"ok":{"type":"noul","instructions":"正常に解釈できますか？"}}}
EOF
```

### 2. Google Gemini Decision 2 (`--provider gemini`)
- キー発行: https://aistudio.google.com/apikey
- ローカル: `export GEMINI_API_KEY="your_key"`（クラウドは `generativelanguage.googleapis.com` を許可ホストへ追加）
```bash
bash "$SKILLS_DIR/ask-decision/scripts/ask-decision.sh" <<'EOF'
{"model":"gemini-decision-2","input":"接続テスト","questions":{"ok":{"type":"noul","instructions":"正常に解釈できますか？"}}}
EOF
```

### 3. OpenAI GPT Decisions (`--provider openai`)
- キー発行: https://platform.openai.com/api-keys
- ローカル: `export OPENAI_API_KEY="your_key"`（クラウドは `api.openai.com` を許可ホストへ追加）
```bash
bash "$SKILLS_DIR/ask-decision/scripts/ask-decision.sh" <<'EOF'
{"model":"gpt-6-luna","input":"接続テスト","questions":[{"type":"predicate","name":"ok","instructions":"正常に解釈できますか？"}]}
EOF
```

---

## トラブルシューティング

- **401 / 403**: API キー未設定・無効、または環境の許可ホスト不足です。上記の設定を確認してください。
- **429 / 503 / 529**: `scripts/ask-decision.sh` が自動で最大 2 回リトライ（2 秒 → 5 秒待機）します。それでも失敗する場合は時間を空けて再試行してください。

---

## Windows PowerShell で使いたい場合

同梱の `scripts/*.sh` は **Mac / Linux (`bash` + `curl`) 中心**です。Windows PowerShell で使いたい場合は、取り込み時に自身の判断・環境に合わせて選んだプロバイダの `SKILL.md`＋`providers/<name>.md` を結合し、PowerShell 版スクリプトを作成して利用してください（未検証の参考スニペットは [ask-jev/README.md](../ask-jev/README.md) を参照）。
