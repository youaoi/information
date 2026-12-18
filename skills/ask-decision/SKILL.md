---
name: ask-decision
description: Delegates classification, scoring, boolean checks, and policy choices to a non-generative decision model (TypeSafe Jev, Gemini Decision 2, or OpenAI GPT Decisions) returning calibrated probabilities. Use when uncertain about a decision or when asked "ask decision", "ask jev", "判断を任せて", "jevに判断させて", "decisionで判断して".
---

# Delegate structured judgment to a decision model

The decision model does not generate prose. Pass concrete facts and typed questions to receive calibrated probabilities, choices, or scores.
<!-- provider-hint-start -->
> **Install tip (minimal footprint)**: Build a single-provider minimal install with `bash <skill-dir>/scripts/build-skill.sh --provider <jev|gemini|openai> --out <target-dir> --force`. If used unbuilt, follow the matching file in `providers/` (`jev.md` / `gemini.md` / `openai.md`).
<!-- provider-hint-end -->

## Decision rules
- Put concrete facts into the input (`state` / `input`); the model has no conversation history.
- Never include secrets (API keys, tokens, credentials, PII) because the input is sent to an external API.
- Batch multiple questions into one request (cheaper and faster).
- Thresholds:
  - Boolean (`noul` / `predicate`): `>= 0.7` = yes, `<= 0.3` = no, `0.3–0.7` = hold.
  - `choice`: use the selected option's probability (or confidence); `< 0.5` = uncertain.
  - `score`: judge by expected score and level probability distribution.
- Pair `choice` with a boolean (`noul` / `predicate`) asking whether none of the options apply.
- On uncertainty, hold range, or irreversible actions, do not decide alone—ask the user.
- Always report the question, answer, and raw probability/score verbatim.

## On auth / network errors
- On HTTP 401 or 403, stop without workarounds and ask the user to verify the API key and allowed host per `README.md`.
