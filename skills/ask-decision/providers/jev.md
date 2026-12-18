## Provider: TypeSafe Jev (`jev-latest`)

Run the bundled script via stdin (do not read the script source):
```bash
bash <skill-dir>/scripts/ask-decision.sh <<'EOF'
{"model":"jev-latest","state":"<facts>","questions":{"<id>":{...}}}
EOF
```
Fallback `curl` (only when scripts are unavailable): `curl -sS --fail-with-body https://api.typesafe.ai/v1/systemone -H "Authorization: Bearer ${TYPESAFE_API_KEY:-proxy}" -H "Content-Type: application/json" --data-binary @-`

Question schemas (`questions` is an object; `state` limit 64k tokens):
- `noul`: `{"type":"noul","instructions":"<true/false statement>"}` → `answers.<id>.noul` (0–1)
- `choice`: `{"type":"choice","instructions":"<what to pick>","criteria":{"a":"desc a","b":"desc b"}}` → `choice`, `probabilities`
- `score`: `{"type":"score","instructions":"<what to rate>","criteria":["low","mid","high"]}` → `score`
