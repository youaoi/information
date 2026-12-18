#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: ask-jev.sh [REQUEST_JSON_FILE|-]

Reads a TypeSafe System One request JSON from REQUEST_JSON_FILE or stdin,
calls the API with automatic retry on HTTP 429/529, and writes the response JSON to stdout.

Environment variables:
  TYPESAFE_API_KEY       API key (falls back to "proxy" when omitted)
  TYPESAFE_API_URL       Override API endpoint (default: https://api.typesafe.ai/v1/systemone)
  ASK_JEV_RETRY_DELAYS   Space-separated retry delays in seconds (default: "2 5")
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

if [[ $# -gt 1 ]]; then
  echo "Error: too many arguments." >&2
  usage >&2
  exit 2
fi

api_url="${TYPESAFE_API_URL:-https://api.typesafe.ai/v1/systemone}"
api_key="${TYPESAFE_API_KEY:-proxy}"
retry_delays_str="${ASK_JEV_RETRY_DELAYS:-2 5}"

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

req_file="$tmp_dir/req.json"
resp_file="$tmp_dir/resp.json"

if [[ $# -eq 1 && "$1" != "-" ]]; then
  if [[ ! -f "$1" ]]; then
    echo "Error: request file not found: $1" >&2
    exit 2
  fi
  cat -- "$1" > "$req_file"
else
  cat > "$req_file"
fi

if [[ ! -s "$req_file" ]]; then
  echo "Error: empty request JSON." >&2
  exit 2
fi

read -r -a retry_delays <<< "$retry_delays_str"
max_retries=${#retry_delays[@]}
attempt=0

while true; do
  set +e
  http_code="$(curl -sS -o "$resp_file" -w '%{http_code}' "$api_url" \
    -H "Authorization: Bearer $api_key" \
    -H "Content-Type: application/json" \
    --data-binary "@$req_file")"
  curl_exit=$?
  set -e

  if [[ $curl_exit -ne 0 ]]; then
    echo "Error: curl failed (exit $curl_exit). Check network access and allowed host (api.typesafe.ai)." >&2
    exit 1
  fi

  case "$http_code" in
    2??)
      cat "$resp_file"
      exit 0
      ;;
    429|529)
      if [[ $attempt -lt $max_retries ]]; then
        delay="${retry_delays[$attempt]}"
        attempt=$((attempt + 1))
        sleep "$delay"
        continue
      fi
      echo "Error: rate limited or overloaded (HTTP $http_code) after $max_retries retries." >&2
      [[ -s "$resp_file" ]] && cat "$resp_file" >&2
      exit 1
      ;;
    401)
      echo "Error: unauthorized (HTTP 401). Set TYPESAFE_API_KEY (issue at https://console.typesafe.ai/keys) or configure the environment network secret for api.typesafe.ai." >&2
      [[ -s "$resp_file" ]] && cat "$resp_file" >&2
      exit 1
      ;;
    403)
      echo "Error: forbidden (HTTP 403). Ensure api.typesafe.ai is allowed by your environment/proxy." >&2
      [[ -s "$resp_file" ]] && cat "$resp_file" >&2
      exit 1
      ;;
    *)
      echo "Error: API returned HTTP $http_code." >&2
      [[ -s "$resp_file" ]] && cat "$resp_file" >&2
      exit 1
      ;;
  esac
done
