#!/usr/bin/env bash
set -euo pipefail

# json-to-ts-action runner.
# Posts the user's JSON sample to the json-to-ts /api/convert endpoint and
# either writes the response to output-path or exposes it as a step output.
# Inputs come in via INPUT_* env vars set by action.yml (composite action
# convention) — never via positional args, so command-injection from a
# JSON sample with quotes/newlines is impossible.

api="${INPUT_API_URL:-https://json-to-ts-app.netlify.app/api/convert}"
mode="${INPUT_MODE:-ts}"
root="${INPUT_ROOT:-Root}"
type_flag="${INPUT_TYPE:-false}"
output_path="${INPUT_OUTPUT_PATH:-}"
json_input="${INPUT_JSON:-}"

if [[ -z "$json_input" ]]; then
  echo "::error::input 'json' is required" >&2
  exit 1
fi

case "$mode" in
  ts|zod|valibot|typescript|interface|type) ;;
  *)
    echo "::error::invalid mode '$mode' (expected: ts | zod | valibot)" >&2
    exit 1
    ;;
esac

case "$type_flag" in
  true|false) ;;
  *)
    echo "::error::invalid type '$type_flag' (expected: true | false)" >&2
    exit 1
    ;;
esac

# Build the request body with jq so quotes / newlines in the JSON sample
# are encoded correctly. --argjson type ensures it's a real boolean.
body=$(jq -n \
  --arg j "$json_input" \
  --arg m "$mode" \
  --arg r "$root" \
  --argjson t "$type_flag" \
  '{json: $j, mode: $m, root: $r, type: $t}')

resp_file=$(mktemp)
trap 'rm -f "$resp_file"' EXIT

http_code=$(curl -sS -X POST "$api" \
  -H 'Content-Type: application/json' \
  --data-binary "$body" \
  -o "$resp_file" \
  -w '%{http_code}' \
  --max-time 30 \
  --retry 2 --retry-delay 1) || {
    echo "::error::curl failed reaching $api (network error or timeout)" >&2
    exit 1
}

if [[ "$http_code" != "200" ]]; then
  err=$(jq -r '.error // empty' "$resp_file" 2>/dev/null || true)
  echo "::error::API returned HTTP $http_code: ${err:-(no error message)}" >&2
  cat "$resp_file" >&2 || true
  exit 1
fi

code=$(jq -r '.output // empty' "$resp_file")
if [[ -z "$code" ]]; then
  echo "::error::API returned empty output" >&2
  cat "$resp_file" >&2
  exit 1
fi

if [[ -n "$output_path" ]]; then
  mkdir -p "$(dirname "$output_path")"
  printf '%s' "$code" > "$output_path"
  bytes=$(wc -c < "$output_path")
  echo "wrote $bytes bytes to $output_path"
else
  # Multi-line $GITHUB_OUTPUT delimiter idiom.
  delim="EOF_${RANDOM}_${RANDOM}_${RANDOM}_$$"
  {
    printf 'code<<%s\n' "$delim"
    printf '%s\n' "$code"
    printf '%s\n' "$delim"
  } >> "$GITHUB_OUTPUT"
  bytes=$(printf '%s' "$code" | wc -c)
  echo "set step output 'code' ($bytes bytes)"
fi
