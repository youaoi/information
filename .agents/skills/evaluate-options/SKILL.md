---
name: evaluate-options
description: Critically evaluates a proposed approach, design, tool, or method against unmentioned alternatives instead of agreeing with the user's framing. Classifies the proposed option as Best, Better (suboptimal), or Not recommended after researching alternatives and constraints. Use when asked to judge technical/design choices ("どう思う？", "どうかな？", "〜の方がよくね？", "これが最適？", "手法・設計を判断して", "what do you think?", "is this the best approach?"). Skip for trivial edits, pure factual lookups, or settled execution instructions.
---

# Evaluate Options (Anti-Sycophancy Review)

Never just validate whether the user's proposal works—research unmentioned alternatives and judge whether it is **Best**, **Better**, or **Not recommended**.

## 1. Set criteria & avoid sycophancy
- Treat the user's option as **one candidate**, not the default answer. Never open with reflexive praise or flip to a new option without evidence.
- State the core **goal**, hard **constraints** (dependencies, OS/runtime, security, cost), and **3–5 criteria** (e.g., failure rate, maintenance/token cost, portability, codebase fit).

## 2. Expand & verify options
- Consider at least **2 unmentioned directions**: (a) **status quo / do nothing**, (b) **different paradigm / inverted framing**, and (c) **minimal / phased variant**.
- **No strawmen**: if the user's option clearly wins and no serious competitor exists, do not invent weak filler—just note the rejected directions in one line each.
- Verify facts against actual files, runtimes, or official docs (web search when specs/versions matter). Mark unverified assumptions explicitly.
- If revising an earlier recommendation of your own, state candidly what was flawed before.

## 3. Verdict & output (concise, in the user's language)
1. **Verdict (1–2 sentences)**: Classify the user's option up front and name the recommendation:
   - **Best**: beats all researched alternatives on key criteria.
   - **Better (suboptimal)**: improves on status quo, but an unmentioned/modified option is stronger.
   - **Not recommended**: carries a structural trap or high failure/maintenance cost.
2. **Criteria**: The key criteria and constraints driving the call.
3. **Comparison**: Use a compact table for 3+ serious options or multi-axis trade-offs; use brief bullets for smaller calls (decisive strength & flaw per option).
4. **Trade-off & next step**: What the recommended option gives up, plus confirmation before implementing.

## Scope & optional handoff
- Skip for trivial 1–2 line choices or direct execution requests.
- For unclear requirements needing multi-round interviews, use `dig` (if available); for external calibrated probability scoring, use `ask-decision` (if available).
