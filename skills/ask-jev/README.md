# ask-jev

> [!IMPORTANT]
> **後継スキル [ask-decision](../ask-decision/README.md) への移行・本スキルの削除を推奨します**
> 新規導入や今後の運用は、TypeSafe Jev・Google Gemini Decision 2・OpenAI GPT Decisions を統一 I/O で切り替えられ、許可プロバイダ固定（`--configure jev`）にも対応した後継スキル [ask-decision](../ask-decision/README.md) をご利用ください。
> トリガー重複を防ぐため、`ask-decision` へ移行した後はローカルの旧 `ask-jev` ディレクトリ（例: `~/.claude/skills/ask-jev` や `~/.agents/skills/ask-jev`）を削除することをおすすめします。

[TypeSafe System One](https://docs.typesafe.ai/llms.txt) の **Jev** に、分類・採点・真偽判定・方針選択などの判断を委ねるスキルです（互換維持用）。

## 含まれるファイル

- [SKILL.md](SKILL.md): AI エージェント向けの最小指示（実行方法と判断ルール）
- [scripts/ask-jev.sh](scripts/ask-jev.sh): API 呼び出し・`429`/`529` 自動リトライ・エラー整形を行う Mac/Linux 用スクリプト
- [README.md](README.md): 本ファイル（インストール・セットアップマニュアル）

## 対応環境

- **Mac / Linux 中心**: 同梱の [scripts/ask-jev.sh](scripts/ask-jev.sh) は `bash` と `curl` のみで動作します（`jq` 等の追加ツールは不要です）。
- **Windows (PowerShell) で使いたい場合**: 本スキルは Mac/Linux 向けスクリプトのみを同梱しています。Windows 環境でスクリプト経由にしたい場合は、取り込み時に自身の判断・環境に合わせて PowerShell 版スクリプトを作成して利用してください（AI エージェントに `scripts/ask-jev.sh` を参考に PowerShell 版を作らせるのも手軽です）。末尾に未検証の参考サンプルも載せています。

## インストール手順（Mac / Linux）

スキルフォルダをユーザー設定のスキルディレクトリへコピーし、スクリプトに実行権限を付与します。

```bash
# 例: Claude Code 向け
mkdir -p ~/.claude/skills
cp -R skills/ask-jev ~/.claude/skills/
chmod +x ~/.claude/skills/ask-jev/scripts/ask-jev.sh
```

※ `~/.agents/skills/` 等を使う環境ではコピー先を合わせて読み替えてください。

## 事前設定（API キー・ネットワーク）

1. [TypeSafe Console](https://console.typesafe.ai/keys) で API キーを発行します。
2. 利用環境に合わせて設定します。
   - **ローカル環境**: 環境変数 `TYPESAFE_API_KEY` を設定します。
     ```bash
     export TYPESAFE_API_KEY="your_api_key_here"
     ```
   - **クラウド実行環境（ネットワーク制限あり）**:
     - 環境の network secret（`api.typesafe.ai`）を設定します（プロキシが認証ヘッダーを付与する構成では `TYPESAFE_API_KEY` 未設定のまま動作します）。
     - 環境の許可ホストに `api.typesafe.ai` を追加します。

## 動作確認

```bash
bash ~/.claude/skills/ask-jev/scripts/ask-jev.sh <<'EOF'
{
  "model": "jev-latest",
  "state": "テスト用の入力です。",
  "questions": {
    "ok": {
      "type": "noul",
      "instructions": "このリクエストは正常に解釈できますか？"
    }
  }
}
EOF
```

JSON が標準出力に返れば準備完了です。

## トラブルシューティング

- **401 Unauthorized**: API キーが未設定または無効です。ローカルでは `TYPESAFE_API_KEY`、クラウドでは `api.typesafe.ai` 向けの network secret を確認してください。
- **403 Forbidden / 接続拒否**: 環境の許可ホストに `api.typesafe.ai` が追加されているか確認してください。
- **429 / 529**: `scripts/ask-jev.sh` が自動で最大 2 回リトライ（2秒 → 5秒待機）します。それでも失敗する場合は少し時間を空けて再実行してください。
- **API 仕様の詳細**: https://docs.typesafe.ai/llms.txt

## 参考: Windows PowerShell サンプル（※未検証）

> [!NOTE]
> 以下の PowerShell サンプルは Mac 環境で作成したため **動作未検証** です。Windows 環境へ取り込む際は、手元で動作確認のうえ必要に応じて調整してください。

```powershell
# scripts/ask-jev.ps1 として配置する例（未検証）
param(
  [string]$InputFile = "-"
)

$ErrorActionPreference = "Stop"
$apiUrl = if ($env:TYPESAFE_API_URL) { $env:TYPESAFE_API_URL } else { "https://api.typesafe.ai/v1/systemone" }
$apiKey = if ($env:TYPESAFE_API_KEY) { $env:TYPESAFE_API_KEY } else { "proxy" }

$body = if ($InputFile -ne "-") {
  Get-Content -Raw -Encoding UTF8 -Path $InputFile
} else {
  [Console]::In.ReadToEnd()
}

if ([string]::IsNullOrWhiteSpace($body)) {
  Write-Error "Error: empty request JSON."
  exit 2
}

$headers = @{
  "Authorization" = "Bearer $apiKey"
  "Content-Type"  = "application/json; charset=utf-8"
}

$retryDelays = @(2, 5)
for ($i = 0; $i -le $retryDelays.Length; $i++) {
  try {
    $resp = Invoke-RestMethod -Method Post -Uri $apiUrl -Headers $headers -Body ([System.Text.Encoding]::UTF8.GetBytes($body))
    $resp | ConvertTo-Json -Depth 20
    exit 0
  } catch {
    $status = $_.Exception.Response.StatusCode.value__
    if (($status -eq 429 -or $status -eq 529) -and $i -lt $retryDelays.Length) {
      Start-Sleep -Seconds $retryDelays[$i]
      continue
    }
    Write-Error "API error (HTTP $status): $($_.Exception.Message)"
    exit 1
  }
}
```
