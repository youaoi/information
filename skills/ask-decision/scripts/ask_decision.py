#!/usr/bin/env python3
"""Unified decision-model wrapper for TypeSafe Jev, Gemini Decision 2, and OpenAI GPT Decisions.

Uses Python 3 standard library only (no external packages) and works across macOS, Linux, and Windows.
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

ALL_PROVIDERS = ("jev", "gemini", "openai")

PROVIDER_SPECS: dict[str, dict[str, Any]] = {
    "jev": {
        "default_model": "jev-latest",
        "url_env": "TYPESAFE_API_URL",
        "default_url": "https://api.typesafe.ai/v1/systemone",
        "key_env": "TYPESAFE_API_KEY",
        "auth_header": "Authorization",
        "auth_prefix": "Bearer ",
        "host": "api.typesafe.ai",
        "key_url": "https://console.typesafe.ai/keys",
        "retry_codes": {429, 529},
    },
    "gemini": {
        "default_model": "gemini-decision-2",
        "url_env": "GEMINI_DECISIONS_URL",
        "default_url": "https://generativelanguage.googleapis.com/v1beta/decisions",
        "key_env": "GEMINI_API_KEY",
        "auth_header": "x-goog-api-key",
        "auth_prefix": "",
        "host": "generativelanguage.googleapis.com",
        "key_url": "https://aistudio.google.com/apikey",
        "retry_codes": {429, 503},
    },
    "openai": {
        "default_model": "gpt-6-luna",
        "url_env": "OPENAI_DECISIONS_URL",
        "default_url": "https://api.openai.com/v1/decisions",
        "key_env": "OPENAI_API_KEY",
        "auth_header": "Authorization",
        "auth_prefix": "Bearer ",
        "host": "api.openai.com",
        "key_url": "https://platform.openai.com/api-keys",
        "retry_codes": {429, 503},
    },
}

NONE_PREFIX = "__none__"


def default_config_path() -> Path:
    return Path(__file__).resolve().parent.parent / "config.json"


def parse_provider_list(raw: str) -> list[str]:
    out: list[str] = []
    for item in raw.split(","):
        p = item.strip().lower()
        if not p:
            continue
        if p not in PROVIDER_SPECS:
            raise ValueError(f"Unknown provider '{p}'. Choose from: {', '.join(ALL_PROVIDERS)}")
        if p not in out:
            out.append(p)
    if not out:
        raise ValueError(f"At least one provider is required ({', '.join(ALL_PROVIDERS)}).")
    return out


def load_allowed_providers(config_path: Path) -> tuple[list[str], bool]:
    """Return (allowed_providers, is_restricted).

    If config.json exists or ASK_DECISION_PROVIDER is set, only those providers are permitted.
    """
    if config_path.is_file():
        try:
            cfg = json.loads(config_path.read_text(encoding="utf-8"))
        except Exception as exc:
            raise ValueError(f"Failed to read config {config_path}: {exc}") from exc
        raw_list = cfg.get("providers")
        if not isinstance(raw_list, list) or not raw_list:
            raise ValueError(f"Invalid config {config_path}: 'providers' must be a non-empty list.")
        providers = parse_provider_list(",".join(str(x) for x in raw_list))
        return providers, True

    env_val = os.environ.get("ASK_DECISION_PROVIDER", "").strip()
    if env_val:
        return parse_provider_list(env_val), True

    return list(ALL_PROVIDERS), False


def resolve_provider(requested: str | None, allowed: list[str], restricted: bool) -> str:
    if requested:
        p = requested.strip().lower()
        if p not in PROVIDER_SPECS:
            raise ValueError(f"Unknown provider '{p}'. Choose from: {', '.join(ALL_PROVIDERS)}")
        if p not in allowed:
            raise ValueError(
                f"Provider '{p}' is disabled by local configuration. Allowed: {', '.join(allowed)}"
            )
        return p

    for p in allowed:
        key_env = PROVIDER_SPECS[p]["key_env"]
        if os.environ.get(key_env, "").strip():
            return p

    # No key env set; pick first allowed (supports proxy-injected auth or yields clear 401 guidance)
    return allowed[0]


def normalize_options(raw_opts: Any) -> dict[str, str]:
    if isinstance(raw_opts, dict):
        if len(raw_opts) < 2:
            raise ValueError("Choice question requires at least 2 options.")
        return {str(k): str(v) for k, v in raw_opts.items()}
    if isinstance(raw_opts, list):
        if len(raw_opts) < 2:
            raise ValueError("Choice question requires at least 2 options.")
        out: dict[str, str] = {}
        for item in raw_opts:
            if isinstance(item, dict) and "value" in item:
                out[str(item["value"])] = str(item.get("description", item["value"]))
            else:
                s = str(item)
                out[s] = s
        return out
    raise ValueError("Choice 'options' must be an object or array.")


def normalize_scale(raw_scale: Any) -> list[str]:
    if isinstance(raw_scale, list) and len(raw_scale) >= 2:
        out: list[str] = []
        for item in raw_scale:
            if isinstance(item, dict):
                label = item.get("value") or item.get("label") or item.get("description")
                out.append(str(label))
            else:
                out.append(str(item))
        return out
    raise ValueError("Score 'scale' must be an array with at least 2 ordered levels.")


def normalize_request(data: dict[str, Any], extra_context: str | None) -> tuple[str, dict[str, dict[str, Any]], str | None]:
    ctx = data.get("context")
    if ctx is None:
        ctx = data.get("state")
    if ctx is None:
        ctx = data.get("input")
    ctx_str = "" if ctx is None else str(ctx)
    if extra_context:
        ctx_str = f"{ctx_str}\n\n{extra_context}".strip() if ctx_str.strip() else extra_context
    if not ctx_str.strip():
        raise ValueError("Missing decision context (provide 'context' in JSON or --context-file).")

    raw_q = data.get("questions")
    if not isinstance(raw_q, dict) or not raw_q:
        raise ValueError("'questions' must be a non-empty JSON object keyed by question ID.")

    questions: dict[str, dict[str, Any]] = {}
    for qid, spec in raw_q.items():
        if not isinstance(spec, dict):
            raise ValueError(f"Question '{qid}' must be an object.")
        qtype = str(spec.get("type", "")).strip().lower()
        if qtype in ("bool", "noul", "predicate"):
            norm_type = "bool"
        elif qtype == "choice":
            norm_type = "choice"
        elif qtype == "score":
            norm_type = "score"
        else:
            raise ValueError(f"Question '{qid}' has unsupported type '{qtype}' (use bool, choice, or score).")

        ask = spec.get("ask") or spec.get("instructions")
        if not ask or not str(ask).strip():
            raise ValueError(f"Question '{qid}' requires 'ask'.")

        entry: dict[str, Any] = {"type": norm_type, "ask": str(ask)}
        if norm_type == "choice":
            raw_opts = spec.get("options") if "options" in spec else (spec.get("criteria") if "criteria" in spec else spec.get("choices"))
            entry["options"] = normalize_options(raw_opts)
            entry["check_none"] = bool(spec.get("check_none", True))
        elif norm_type == "score":
            raw_scale = spec.get("scale") if "scale" in spec else (spec.get("criteria") if "criteria" in spec else spec.get("levels"))
            entry["scale"] = normalize_scale(raw_scale)
        questions[str(qid)] = entry

    model_override = data.get("model")
    return ctx_str, questions, (str(model_override) if model_override else None)


def build_provider_payload(
    provider: str,
    model: str,
    context: str,
    questions: dict[str, dict[str, Any]],
) -> dict[str, Any]:
    if provider in ("jev", "gemini"):
        q_map: dict[str, Any] = {}
        for qid, q in questions.items():
            if q["type"] == "bool":
                q_map[qid] = {"type": "noul", "instructions": q["ask"]}
            elif q["type"] == "choice":
                q_map[qid] = {"type": "choice", "instructions": q["ask"], "criteria": q["options"]}
                if q["check_none"]:
                    opts_desc = ", ".join(f"{k} ({v})" for k, v in q["options"].items())
                    q_map[f"{NONE_PREFIX}{qid}"] = {
                        "type": "noul",
                        "instructions": f"For the question '{q['ask']}', none of the options ({opts_desc}) apply.",
                    }
            elif q["type"] == "score":
                q_map[qid] = {"type": "score", "instructions": q["ask"], "criteria": q["scale"]}
        input_key = "state" if provider == "jev" else "input"
        return {"model": model, input_key: context, "questions": q_map}

    # OpenAI GPT Decisions
    q_list: list[dict[str, Any]] = []
    for qid, q in questions.items():
        if q["type"] == "bool":
            q_list.append({"type": "predicate", "name": qid, "instructions": q["ask"]})
        elif q["type"] == "choice":
            choices = [{"value": k, "description": v} for k, v in q["options"].items()]
            q_list.append({"type": "choice", "name": qid, "instructions": q["ask"], "choices": choices})
            if q["check_none"]:
                opts_desc = ", ".join(f"{k} ({v})" for k, v in q["options"].items())
                q_list.append(
                    {
                        "type": "predicate",
                        "name": f"{NONE_PREFIX}{qid}",
                        "instructions": f"For the question '{q['ask']}', none of the options ({opts_desc}) apply.",
                    }
                )
        elif q["type"] == "score":
            levels = [{"value": lv, "description": lv} for lv in q["scale"]]
            q_list.append({"type": "score", "name": qid, "instructions": q["ask"], "levels": levels})
    return {"model": model, "input": context, "questions": q_list}


def call_api(provider: str, payload: dict[str, Any], timeout: float) -> dict[str, Any]:
    spec = PROVIDER_SPECS[provider]
    url = os.environ.get(spec["url_env"], "").strip() or spec["default_url"]
    api_key = os.environ.get(spec["key_env"], "").strip() or "proxy"
    delays_raw = os.environ.get("ASK_DECISION_RETRY_DELAYS", "2 5").split()
    delays = [float(x) for x in delays_raw] if delays_raw else []

    body_bytes = json.dumps(payload, ensure_ascii=False).encode("utf-8")
    headers = {
        spec["auth_header"]: f"{spec['auth_prefix']}{api_key}",
        "Content-Type": "application/json",
    }

    attempt = 0
    while True:
        req = urllib.request.Request(url, data=body_bytes, headers=headers, method="POST")
        try:
            with urllib.request.urlopen(req, timeout=timeout) as resp:
                raw = resp.read().decode("utf-8")
                return json.loads(raw)
        except urllib.error.HTTPError as err:
            code = err.code
            err_body = err.read().decode("utf-8", errors="replace").strip()
            if code in spec["retry_codes"] and attempt < len(delays):
                time.sleep(delays[attempt])
                attempt += 1
                continue
            if code == 401:
                raise RuntimeError(
                    f"Unauthorized (HTTP 401) for {provider}. Set {spec['key_env']} ({spec['key_url']}) "
                    f"or configure network secret for {spec['host']}.\n{err_body}"
                ) from err
            if code == 403:
                raise RuntimeError(
                    f"Forbidden (HTTP 403) for {provider}. Check {spec['key_env']} and ensure "
                    f"{spec['host']} is allowed by your environment/proxy.\n{err_body}"
                ) from err
            if code in spec["retry_codes"]:
                raise RuntimeError(
                    f"Rate limited or unavailable (HTTP {code}) for {provider} after {len(delays)} retries.\n{err_body}"
                ) from err
            raise RuntimeError(f"API error (HTTP {code}) for {provider}.\n{err_body}") from err
        except urllib.error.URLError as err:
            raise RuntimeError(
                f"Network error calling {provider} ({spec['host']}): {err.reason}. "
                f"Check network access and allowed hosts."
            ) from err


def extract_answers_map(provider: str, raw_resp: dict[str, Any]) -> dict[str, dict[str, Any]]:
    answers = raw_resp.get("answers")
    if isinstance(answers, dict):
        return answers
    if isinstance(answers, list):
        mapped: dict[str, dict[str, Any]] = {}
        for item in answers:
            if isinstance(item, dict) and "name" in item:
                mapped[str(item["name"])] = item
        return mapped
    raise RuntimeError(f"Unexpected response format from {provider}: missing 'answers'.")


def normalize_response(
    provider: str,
    requested_model: str,
    questions: dict[str, dict[str, Any]],
    raw_resp: dict[str, Any],
) -> dict[str, Any]:
    ans_map = extract_answers_map(provider, raw_resp)
    results: dict[str, dict[str, Any]] = {}
    needs_confirm = False

    for qid, q in questions.items():
        raw = ans_map.get(qid, {})
        if q["type"] == "bool":
            prob = raw.get("noul")
            if prob is None:
                prob = raw.get("probability")
            if prob is None:
                raise RuntimeError(f"Missing probability for bool question '{qid}'.")
            p = float(prob)
            if p >= 0.7:
                verdict = "yes"
            elif p <= 0.3:
                verdict = "no"
            else:
                verdict = "hold"
                needs_confirm = True
            results[qid] = {"type": "bool", "verdict": verdict, "probability": round(p, 4)}

        elif q["type"] == "choice":
            chosen = raw.get("choice") if "choice" in raw else raw.get("value")
            probs_raw = raw.get("probabilities")
            probs: dict[str, float] = {}
            if isinstance(probs_raw, dict):
                probs = {str(k): round(float(v), 4) for k, v in probs_raw.items()}
            p_val: float | None = None
            if chosen is not None and str(chosen) in probs:
                p_val = probs[str(chosen)]
            elif raw.get("probability") is not None:
                p_val = float(raw["probability"])
            elif raw.get("confidence") is not None:
                p_val = float(raw["confidence"])

            none_prob: float | None = None
            if q.get("check_none"):
                none_raw = ans_map.get(f"{NONE_PREFIX}{qid}", {})
                np_val = none_raw.get("noul") if "noul" in none_raw else none_raw.get("probability")
                if np_val is not None:
                    none_prob = round(float(np_val), 4)

            if none_prob is not None and none_prob >= 0.5:
                verdict = "none_applicable"
                needs_confirm = True
            elif p_val is None or p_val < 0.5:
                verdict = "uncertain"
                needs_confirm = True
            else:
                verdict = "certain"

            res: dict[str, Any] = {
                "type": "choice",
                "verdict": verdict,
                "choice": str(chosen) if chosen is not None else "",
                "probability": round(p_val, 4) if p_val is not None else None,
            }
            if probs:
                res["probabilities"] = probs
            if none_prob is not None:
                res["none_probability"] = none_prob
            results[qid] = res

        elif q["type"] == "score":
            score_val = raw.get("score")
            res = {"type": "score", "score": round(float(score_val), 4) if score_val is not None else None}
            if raw.get("level") is not None:
                res["level"] = str(raw["level"])
            if isinstance(raw.get("probabilities"), dict):
                res["probabilities"] = {str(k): round(float(v), 4) for k, v in raw["probabilities"].items()}
            if raw.get("confidence") is not None:
                res["confidence"] = round(float(raw["confidence"]), 4)
            results[qid] = res

    return {
        "provider": provider,
        "model": str(raw_resp.get("model") or requested_model),
        "confirm": needs_confirm,
        "results": results,
    }


def format_compact(norm: dict[str, Any]) -> str:
    confirm_str = "yes" if norm["confirm"] else "no"
    lines = [f"provider={norm['provider']} model={norm['model']} confirm={confirm_str}"]
    for qid, r in norm["results"].items():
        if r["type"] == "bool":
            lines.append(f"{qid} [bool] => {r['verdict']} (p={r['probability']:.2f})")
        elif r["type"] == "choice":
            parts = []
            if r["probability"] is not None:
                parts.append(f"p={r['probability']:.2f}")
            if r.get("none_probability") is not None:
                parts.append(f"none={r['none_probability']:.2f}")
            parts.append(r["verdict"])
            head = f"{qid} [choice] => {r['choice']} ({', '.join(parts)})"
            if r.get("probabilities"):
                dist = ", ".join(f"{k}={v:.2f}" for k, v in r["probabilities"].items())
                head = f"{head} | {dist}"
            lines.append(head)
        elif r["type"] == "score":
            score_part = f"{r['score']:.2f}" if r["score"] is not None else "n/a"
            if r.get("level"):
                score_part = f"{r['level']} ({score_part})"
            extras = []
            if r.get("confidence") is not None:
                extras.append(f"conf={r['confidence']:.2f}")
            head = f"{qid} [score] => {score_part}" + (f" ({', '.join(extras)})" if extras else "")
            if r.get("probabilities"):
                dist = ", ".join(f"{k}={v:.2f}" for k, v in r["probabilities"].items())
                head = f"{head} | {dist}"
            lines.append(head)
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Unified decision-model wrapper (TypeSafe Jev / Gemini Decision 2 / OpenAI GPT Decisions)."
    )
    parser.add_argument("request_file", nargs="?", help="Path to request JSON file (or '-' for stdin).")
    parser.add_argument("--context-file", help="Optional raw text file merged into 'context' (no JSON escaping needed).")
    parser.add_argument("--rm", action="store_true", help="Remove request_file (and --context-file) after reading.")
    parser.add_argument("--provider", help="Provider override (must be permitted by config.json if present).")
    parser.add_argument("--model", help="Override default model ID for the chosen provider.")
    parser.add_argument("--config", help="Path to config.json (default: <skill-dir>/config.json).")
    parser.add_argument(
        "--configure",
        metavar="PROVIDERS",
        help="Write allowed providers in priority order to config.json (e.g. 'jev' or 'gemini,jev') and exit.",
    )
    parser.add_argument("--json", action="store_true", dest="as_json", help="Output normalized JSON instead of compact text.")
    parser.add_argument("--timeout", type=float, default=30.0, help="HTTP timeout in seconds (default: 30).")
    args = parser.parse_args()

    config_path = Path(args.config) if args.config else default_config_path()

    if args.configure:
        try:
            providers = parse_provider_list(args.configure)
        except ValueError as exc:
            print(f"Error: {exc}", file=sys.stderr)
            return 2
        config_path.parent.mkdir(parents=True, exist_ok=True)
        config_path.write_text(json.dumps({"providers": providers}, indent=2) + "\n", encoding="utf-8")
        print(f"Configured {config_path}: providers={providers}")
        return 0

    if not args.request_file:
        print("Error: request_file is required (or use --configure).", file=sys.stderr)
        return 2

    cleanup_paths: list[Path] = []
    if args.rm:
        if args.request_file != "-":
            cleanup_paths.append(Path(args.request_file))
        if args.context_file:
            cleanup_paths.append(Path(args.context_file))

    try:
        allowed, restricted = load_allowed_providers(config_path)
        provider = resolve_provider(args.provider, allowed, restricted)

        if args.request_file == "-":
            raw_text = sys.stdin.read()
        else:
            req_path = Path(args.request_file)
            if not req_path.is_file():
                raise ValueError(f"Request file not found: {req_path}")
            raw_text = req_path.read_text(encoding="utf-8")

        if not raw_text.strip():
            raise ValueError("Empty request JSON.")
        data = json.loads(raw_text)
        if not isinstance(data, dict):
            raise ValueError("Request JSON root must be an object.")

        extra_context: str | None = None
        if args.context_file:
            ctx_path = Path(args.context_file)
            if not ctx_path.is_file():
                raise ValueError(f"Context file not found: {ctx_path}")
            extra_context = ctx_path.read_text(encoding="utf-8")

        context, questions, json_model = normalize_request(data, extra_context)
        model = args.model or json_model or PROVIDER_SPECS[provider]["default_model"]
        payload = build_provider_payload(provider, model, context, questions)
    except (ValueError, json.JSONDecodeError) as exc:
        print(f"Error: {exc}", file=sys.stderr)
        return 2
    finally:
        for p in cleanup_paths:
            try:
                p.unlink(missing_ok=True)
            except OSError:
                pass

    try:
        raw_resp = call_api(provider, payload, timeout=args.timeout)
        norm = normalize_response(provider, model, questions, raw_resp)
    except RuntimeError as exc:
        print(f"Error: {exc}", file=sys.stderr)
        return 1

    if args.as_json:
        print(json.dumps(norm, ensure_ascii=False, indent=2))
    else:
        print(format_compact(norm))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
