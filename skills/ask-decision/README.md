# ask-decision

**TypeSafe Jev**・**Google Gemini Decision 2**・**OpenAI GPT Decisions** を 1 つの統一 I/O で切り替えられる判断委譲スキルです（[ask-jev](../ask-jev/README.md) の後継版）。

- **ビルド不要の 3 ファイル構成**: `SKILL.md`（英語・約 30 行）・`README.md`・`scripts/ask_decision.py` のみ。
- **Python 3 標準ライブラリのみ（依存ゼロ）**: `pip install` や `curl` 不要で、**Mac / Linux / Windows PowerShell で同じコマンドがそのまま動作**します。
- **許可プロバイダ固定（他の口を潰す）**: 導入時に `--configure` で 3 行の `config.json` を作ると、**許可リスト外の API はキーが環境にあっても `--provider` 指定されても即拒否**し、意図しない課金や誤送信を防げます。

> [!IMPORTANT]
> **`ask-jev` を導入済みの方へ（削除推奨）**
> `ask-decision` は `ask-jev` の完全上位互換（`--configure jev` で Jev 専用化可能）であり、トリガーも重複します。移行後は重複読み込みを防ぐため、ローカルの旧 `ask-jev` を削除することを強くおすすめします。
> ```bash
> rm -rf ~/.claude/skills/ask-jev   # ~/.agents/skills/ask-jev 等を使っている場合はそちらも削除
> ```

---

## 対応プロバイダ比較

| プロバイダ名 | サービス / デフォルトモデル | 環境変数 | 許可ホスト |
|---|---|---|---|
| `jev` | TypeSafe System One (`jev-latest`) | `TYPESAFE_API_KEY` | `api.typesafe.ai` |
| `gemini` | Google Gemini Decision 2 (`gemini-decision-2`) | `GEMINI_API_KEY` | `generativelanguage.googleapis.com` |
| `openai` | OpenAI GPT Decisions (`gpt-6-luna`) | `OPENAI_API_KEY` | `api.openai.com` |

※ 検証状況: `jev` は本番 API 疎通確認済みです。`gemini`・`openai` は公式仕様に基づき実装しローカル HTTP モックで動作確認済みですが、本番 API への実疎通は未検証です（初回導入時に下記の動作確認をお試しください）。

---

## インストール手順（Mac / Linux / Windows 共通）

### 1. フォルダをコピーする
```bash
# Mac / Linux 例（Antigravity 等なら "$HOME/.agents/skills"）
SKILLS_DIR="$HOME/.claude/skills"
mkdir -p "$SKILLS_DIR"
cp -R information/skills/ask-decision "$SKILLS_DIR/"
chmod +x "$SKILLS_DIR/ask-decision/scripts/ask_decision.py"

# 旧 ask-jev を導入済みなら削除を推奨
rm -rf "$SKILLS_DIR/ask-jev"
```

```powershell
# Windows PowerShell 例
$SkillsDir = "$HOME\.claude\skills"
New-Item -ItemType Directory -Force $SkillsDir | Out-Null
Copy-Item -Recurse -Force "information\skills\ask-decision" "$SkillsDir\"
Remove-Item -Recurse -Force "$SkillsDir\ask-jev" -ErrorAction SilentlyContinue
```

### 2. 使うプロバイダと優先順を固定する（他の口を潰す・推奨）

```bash
# 例 1: Jev だけ許可（Gemini / OpenAI の口を完全に閉じる）
python3 "$SKILLS_DIR/ask-decision/scripts/ask_decision.py" --configure jev

# 例 2: Gemini をデフォルトにし、明示時だけ Jev も許可（OpenAI の口を閉じる）
python3 "$SKILLS_DIR/ask-decision/scripts/ask_decision.py" --configure gemini,jev

# 例 3: OpenAI だけ許可
python3 "$SKILLS_DIR/ask-decision/scripts/ask_decision.py" --configure openai
```

これにより `$SKILLS_DIR/ask-decision/config.json`（例: `{"providers": ["jev"]}`）が作成されます。
- `config.json` はスキル更新（`SKILL.md` や `ask_decision.py` の上書きコピー）でも保持されます。
- 優先順や許可プロバイダを変えたいときは、同じ `--configure` コマンドを再実行するだけです。
- `config.json` が無い場合は、環境変数 `ASK_DECISION_PROVIDER`（カンマ区切り可）、それも無ければ設定済み API キーから `jev` → `gemini` → `openai` の順で自動選択します。
- ※ コード内に未使用プロバイダの URL 文字列を残したくない場合は、取り込み時に自身の判断で `scripts/ask_decision.py` の `PROVIDER_SPECS` から該当エントリを削除しても動作します。

---

## API キー設定と動作確認

使うプロバイダのキーを発行し、環境変数を設定します（クラウド環境は対象ホストを許可リストへ追加）。
- **Jev**: `TYPESAFE_API_KEY`（https://console.typesafe.ai/keys / 仕様 https://docs.typesafe.ai/llms.txt）
- **Gemini Decision 2**: `GEMINI_API_KEY`（https://aistudio.google.com/apikey）
- **OpenAI GPT Decisions**: `OPENAI_API_KEY`（https://platform.openai.com/api-keys）

動作確認（プロバイダに関係なく **同じ JSON** で動きます）:
```bash
python3 -c '
import json, pathlib
req = {
  "context": "接続テスト用の入力です。",
  "questions": {
    "ok": {"type": "bool", "ask": "このリクエストは正常に解釈できますか？"}
  }
}
pathlib.Path("/tmp/decision-test.json").write_text(json.dumps(req, ensure_ascii=False), encoding="utf-8")
'
python3 "$SKILLS_DIR/ask-decision/scripts/ask_decision.py" /tmp/decision-test.json --rm
```

次のように 2 行で返れば準備完了です（`--json` を付けると正規化 JSON で返ります）：
```text
provider=jev model=jev-1.14.0 confirm=no
ok [bool] => yes (p=0.95)
```

---

## 統一 I/O 仕様（概要）

- **入力**: 純粋な JSON ファイル（ヒアドキュメント不要、`--rm` で自動削除）。巨大な `git diff` やログをエスケープせずに渡したい場合は `--context-file <raw.txt>` を併用できます。
  - `type`: `bool` / `choice`（自動で `none` チェック付与、`"check_none": false` で無効化可） / `score`
- **出力**: 1 行目に `provider=... model=... confirm=yes|no`、続けて 1 質問 1 行のコンパクトテキスト（機械処理用に `--json` 対応）。
- **リトライ**: `429` / `503` / `529` を最大 2 回自動リトライ（2 秒 → 5 秒待機、`ASK_DECISION_RETRY_DELAYS` で上書き可）。
