---
name: ask-jev
description: TypeSafe の Jev に判断を任せる。分類・採点・真偽判定・方針選択で迷った時、「jevに判断させて」と言われた時に使う。
---

# Jev(TypeSafe System One)に判断を任せる

Jev は文章を生成しない。state(判断材料)と型付き質問を渡すと確率付きの答えが返る。

## 呼び出し
同梱スクリプト `scripts/ask-jev.sh` に JSON を標準入力で渡す(スクリプトの中身は読む必要なし)。
```bash
bash <skill-dir>/scripts/ask-jev.sh <<'EOF'
{"model":"jev-latest","state":"<材料>","questions":{"<id>":{...}}}
EOF
```
※ スクリプトを使えない環境のみ直接 `curl`: `curl -sS --fail-with-body https://api.typesafe.ai/v1/systemone -H "Authorization: Bearer ${TYPESAFE_API_KEY:-proxy}" -H "Content-Type: application/json" --data-binary @-`

質問の型(`questions` の各値):
- Choice: `{"type":"choice","instructions":"何を選ぶか","criteria":{"a":"aの説明","b":"bの説明"}}`
- Score: `{"type":"score","instructions":"何を採点","criteria":["低い段階","中","高い段階"]}`
- Noul: `{"type":"noul","instructions":"真偽を問う文"}` → 0〜1 の確率
- 1回のリクエストに複数の質問を入れられる(まとめた方が安く速い)。

## 判断のルール
- state には判断に必要な事実を具体的に入れる(Jev はこの会話を知らない)。上限 64k トークン。
- 外部 API へ送信するため、state に秘密情報(鍵・トークン・個人情報)を含めない。
- Choice は選ぶ選択肢の probability、Noul は値そのもの、Score は各段階の分布/期待値で判断する。
  - Noul: 0.7以上=はい、0.3以下=いいえ、その間は保留。Choice: 0.5未満は不確か。
- 不確かな時・取り返しのつかない操作の時は自分で決めず、ユーザーに確認する。
- 結果を伝える時は、質問・答え・確率をそのまま示す。
- Choice には「どれも当てはまらない」かを問う Noul を添えると安全。

## エラー時
- 401 / 403 が出た場合は回避や試行錯誤をせず停止し、`README.md` に沿って API キー設定や許可ホスト(`api.typesafe.ai`)の確認をユーザーへ案内する。
