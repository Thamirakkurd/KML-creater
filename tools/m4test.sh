#!/usr/bin/env bash
# m4test.sh - call a MiniMax model from the terminal, print the answer and the real cost.
# Requires: curl, jq, and MINIMAX_API_KEY in the environment.
set -eo pipefail

MODEL="MiniMax-M4"
EFFORT="high"
MAXTOK=4096
FILES=()
MSG=""

usage() {
  cat <<'EOF'
usage: m4test.sh [options] "your task"
  --model ID     MiniMax-M4 (default) | MiniMax-M3.1-Flash | MiniMax-M3
  --effort LEVEL low | medium | high | xhigh | max   (default: high)
  --maxtok N     max output tokens (default 4096)
  --file PATH    append a file to the prompt (repeatable)
  -h, --help     this text

  export MINIMAX_API_KEY=sk-...   # M Plan key (sk-cp-..) or pay-as-you-go (sk-api-..)
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --model)  MODEL="$2"; shift 2;;
    --effort) EFFORT="$2"; shift 2;;
    --maxtok) MAXTOK="$2"; shift 2;;
    --file)   FILES+=("$2"); shift 2;;
    -h|--help) usage; exit 0;;
    *)        MSG="$1"; shift;;
  esac
done

if [ -z "$MINIMAX_API_KEY" ]; then
  echo "MINIMAX_API_KEY is not set." >&2
  echo "  export MINIMAX_API_KEY=sk-..." >&2
  exit 1
fi

CONTENT="$MSG"
for f in ${FILES[@]+"${FILES[@]}"}; do
  if [ ! -f "$f" ]; then echo "missing file: $f" >&2; exit 1; fi
  CONTENT="$CONTENT

--- FILE: $f ---
$(cat "$f")"
done

case "$MODEL" in
  MiniMax-M3.1-Flash|MiniMax-M3) PIN=0.15; POUT=0.60;;
  *)                             PIN=0.80; POUT=3.10;;
esac

PAYLOAD=$(jq -n --arg m "$CONTENT" --arg model "$MODEL" --arg e "$EFFORT" --argjson mt "$MAXTOK"   '{model:$model, output_config:{effort:$e}, max_tokens:$mt, messages:[{role:"user",content:$m}]}')

RESP=$(curl -sS --max-time 600 https://api.minimax.io/anthropic/v1/messages \
  -H "Authorization: Bearer $MINIMAX_API_KEY" \
  -H "Content-Type: application/json" \
  -d "$PAYLOAD")

if echo "$RESP" | jq -e '.error' >/dev/null 2>&1; then
  echo "API error:" >&2
  echo "$RESP" | jq -r '.error.message // .error' >&2
  exit 1
fi

echo "$RESP" | jq -r '.content[]? | if .type=="thinking" then "=== THINKING ===\n"+.thinking elif .type=="text" then "=== ANSWER ===\n"+.text else empty end'

IN=$(echo "$RESP" | jq -r '.usage.input_tokens // 0')
OUT=$(echo "$RESP" | jq -r '.usage.output_tokens // 0')
COST=$(awk -v i="$IN" -v o="$OUT" -v pi="$PIN" -v po="$POUT" 'BEGIN{printf "%.4f", (i*pi+o*po)/1000000}')
echo ""
echo "--- USAGE --- $MODEL | effort=$EFFORT | in=$IN out=$OUT | cost≈\$$COST (\$$PIN/M in, \$$POUT/M out)"
