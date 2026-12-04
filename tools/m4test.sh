#!/usr/bin/env bash
# m4test.sh - call a MiniMax model from the terminal, print the answer and the real cost.
# Needs: curl, jq, and MINIMAX_API_KEY in the environment.
set -eo pipefail

MODEL="MiniMax-M4"
EFFORT="high"
MAXTOK=4096
API="anthropic"
FILES=()
MSG=""
PROBE=0

usage() {
  cat <<'EOF'
usage: m4test.sh [options] "your task"
  --api WHICH    anthropic (default) | openai
  --model ID     MiniMax-M4 (default) | MiniMax-M3.1-Flash | MiniMax-M3
  --effort LEVEL low | medium | high | xhigh | max   (default: high)
  --maxtok N     max output tokens (default 4096)
  --file PATH    append a file to the prompt (repeatable)
  --probe        tiny 8-token call to check the key works
  -h, --help     this text

  export MINIMAX_API_KEY=sk-...
  Keys: pay-as-you-go -> console "API Keys > Create new secret key"
        M Plan        -> console "Plan Details" subscription key
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --api)    API="$2"; shift 2;;
    --model)  MODEL="$2"; shift 2;;
    --effort) EFFORT="$2"; shift 2;;
    --maxtok) MAXTOK="$2"; shift 2;;
    --file)   FILES+=("$2"); shift 2;;
    --probe)  PROBE=1; shift;;
    -h|--help) usage; exit 0;;
    *)        MSG="$1"; shift;;
  esac
done

if [ -z "${MINIMAX_API_KEY:-}" ]; then
  echo "MINIMAX_API_KEY is not set." >&2
  echo "  export MINIMAX_API_KEY=sk-..." >&2
  exit 1
fi

if [ "$PROBE" = "1" ]; then
  MSG="hi"; MAXTOK=8; EFFORT="low"
fi

CONTENT="$MSG"
for f in ${FILES[@]+"${FILES[@]}"}; do
  if [ ! -f "$f" ]; then
    echo "missing file: $f" >&2
    echo "  cwd is: $(pwd)" >&2
    echo "  use an absolute path, or cd into your repo first" >&2
    exit 1
  fi
  CONTENT="$CONTENT

--- FILE: $f ---
$(cat "$f")"
done

case "$MODEL" in
  MiniMax-M3.1-Flash|MiniMax-M3) PIN=0.15; POUT=0.60;;
  *)                             PIN=0.80; POUT=3.10;;
esac

if [ "$API" = "openai" ]; then
  URL="https://api.minimax.io/v1/chat/completions"
  PAYLOAD=$(jq -n --arg m "$CONTENT" --arg model "$MODEL" --arg e "$EFFORT" --argjson mt "$MAXTOK" \
    '{model:$model, reasoning_effort:$e, max_tokens:$mt, messages:[{role:"user",content:$m}]}')
else
  URL="https://api.minimax.io/anthropic/v1/messages"
  PAYLOAD=$(jq -n --arg m "$CONTENT" --arg model "$MODEL" --arg e "$EFFORT" --argjson mt "$MAXTOK" \
    '{model:$model, output_config:{effort:$e}, max_tokens:$mt, messages:[{role:"user",content:$m}]}')
fi

# send the key in every header the two endpoints accept
RESP=$(curl -sS --max-time 600 "$URL" \
  -H "Authorization: Bearer $MINIMAX_API_KEY" \
  -H "X-Api-Key: $MINIMAX_API_KEY" \
  -H "anthropic-version: 2023-06-01" \
  -H "Content-Type: application/json" \
  -d "$PAYLOAD")

ERR=$(echo "$RESP" | jq -r '.error.message // .message // empty' 2>/dev/null || true)
if [ -n "$ERR" ]; then
  echo "API error: $ERR" >&2
  if echo "$ERR" | grep -qi "api secret key\|login fail"; then
    echo "" >&2
    echo "That is an AUTH failure, not a quota failure." >&2
    echo "  - endpoint used : $URL" >&2
    echo "  - key type      : $MINIMAX_API_KEY (pay-as-you-go key, or M Plan subscription key)" >&2
    echo "  - Get the right key:" >&2
    echo "      pay-as-you-go : platform.minimax.io -> API Keys -> Create new secret key" >&2
    echo "      M Plan        : platform.minimax.io -> Plan Details -> subscription key" >&2
    echo "  - try the other endpoint:  --api openai" >&2
  fi
  exit 1
fi

if [ "$PROBE" = "1" ]; then
  echo "KEY OK - $MODEL via $API endpoint, $EFFORT effort."
  echo "$RESP" | jq -r '"probe usage: in=\(.usage.input_tokens // .usage.prompt_tokens // 0) out=\(.usage.output_tokens // .usage.completion_tokens // 0)"'
  exit 0
fi

if [ "$API" = "openai" ]; then
  echo "$RESP" | jq -r '.choices[0].message.reasoning_content? // empty | "=== THINKING ===\n" + .'
  echo "$RESP" | jq -r '.choices[0].message.content // empty | "=== ANSWER ===\n" + .'
else
  echo "$RESP" | jq -r '.content[]? | if .type=="thinking" then "=== THINKING ===\n"+.thinking elif .type=="text" then "=== ANSWER ===\n"+.text else empty end'
fi

IN=$(echo "$RESP" | jq -r '.usage.input_tokens // .usage.prompt_tokens // 0')
OUT=$(echo "$RESP" | jq -r '.usage.output_tokens // .usage.completion_tokens // 0')
COST=$(awk -v i="$IN" -v o="$OUT" -v pi="$PIN" -v po="$POUT" 'BEGIN{printf "%.4f", (i*pi+o*po)/1000000}')
echo ""
echo "--- USAGE --- $MODEL | api=$API | effort=$EFFORT | in=$IN out=$OUT | cost≈\$$COST (\$$PIN/M in, \$$POUT/M out)"
