## Provider: Google Gemini Decision 2 (`gemini-decision-2`)

Run the bundled script via stdin (do not read the script source):
```bash
bash <skill-dir>/scripts/ask-decision.sh <<'EOF'
{"model":"gemini-decision-2","input":"<facts>","questions":{"<id>":{...}}}
EOF
```
Fallback `curl` (only when scripts are unavailable): `curl -sS --fail-with-body https://generativelanguage.googleapis.com/v1beta/decisions -H "x-goog-api-key: ${GEMINI_API_KEY:-proxy}" -H "Content-Type: application/json" --data-binary @-`

Question schemas (`questions` is an object):
- `noul`: `{"type":"noul","instructions":"<true/false statement>"}` → `answers.<id>.noul`, `confidence`
- `choice`: `{"type":"choice","instructions":"<what to pick>","criteria":{"a":"desc a","b":"desc b"}}` → `choice`, `probabilities`, `confidence`
- `score`: `{"type":"score","instructions":"<what to rate>","criteria":["low","mid","high"]}` → `score`, `probabilities`, `confidence`
