---
name: ask-decision
description: Delegates classification, scoring, boolean checks, and policy choices to a non-generative decision model (TypeSafe Jev, Gemini Decision 2, or OpenAI GPT Decisions) returning calibrated probabilities. Use when uncertain about a decision or when asked "ask decision", "ask jev", "判断を任せて", "jevに判断させて", "decisionで判断して".
---

# Delegate structured judgment to a decision model

The decision model does not generate prose. Write a request JSON file (avoid shell heredocs) and run the bundled script (do not read the script source).

## Run
1. Write a temporary JSON file (e.g. `/tmp/decision.json`):
```json
{
  "context": "Concrete facts (no secrets or PII)",
  "questions": {
    "q_bool": { "type": "bool", "ask": "True/false question?" },
    "q_choice": { "type": "choice", "ask": "Which option?", "options": { "a": "desc a", "b": "desc b" } },
    "q_score": { "type": "score", "ask": "Rate severity", "scale": ["low", "mid", "high"] }
  }
}
```
2. Execute (pass `--rm` to auto-delete temp files; pass `--context-file <raw.txt>` for large diffs/logs instead of escaping them into JSON):
```bash
python3 <skill-dir>/scripts/ask_decision.py /tmp/decision.json --rm
```
- Optional flags: `--provider <jev|gemini|openai>` (only if permitted by local `config.json`), `--model <id>`, `--json`.
- Batch multiple questions into one request. `choice` automatically includes a "none apply" boolean check (`"check_none": false` to disable).

## Decision & reporting rules
- Provide concrete facts in `context`; the model has no conversation history. Never send API keys, tokens, credentials, or PII.
- Output starts with `provider=... model=... confirm=yes|no` followed by one line per question (`verdict`, raw `p` / `none` / `score`).
  - `bool`: `>=0.7` yes, `<=0.3` no, `0.3–0.7` hold. `choice`: `p<0.5` uncertain, `none>=0.5` none_applicable.
- When `confirm=yes` or the action is irreversible, do not decide alone—ask the user.
- Always report the question, answer, and raw probability/score verbatim.
- On HTTP 401/403 or disabled-provider errors, stop without workarounds and refer the user to `README.md`.
