## Provider: OpenAI GPT Decisions (`gpt-6-luna`)

Run the bundled script via stdin (do not read the script source):
```bash
bash <skill-dir>/scripts/ask-decision.sh <<'EOF'
{"model":"gpt-6-luna","input":"<facts>","questions":[{...}]}
EOF
```
Fallback `curl` (only when scripts are unavailable): `curl -sS --fail-with-body https://api.openai.com/v1/decisions -H "Authorization: Bearer ${OPENAI_API_KEY:-proxy}" -H "Content-Type: application/json" --data-binary @-`

Question schemas (`questions` is an array; each item requires `"name"`):
- `predicate`: `{"type":"predicate","name":"<id>","instructions":"<true/false statement>"}` → `probability` (0–1)
- `choice`: `{"type":"choice","name":"<id>","instructions":"<what to pick>","choices":[{"value":"a","description":"desc a"},{"value":"b","description":"desc b"}]}` → `value`, `confidence`
- `score`: `{"type":"score","name":"<id>","instructions":"<what to rate>","levels":[{"value":"low","description":"..."},{"value":"high","description":"..."}]}` → `level`, `score`, `confidence`
