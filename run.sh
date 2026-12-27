#!/usr/bin/env bash
# Start the server: OpenAI-compatible API and web UI on http://127.0.0.1:8080
# env: CTX=262144 (up to 524288 on 24 GB)  PORT=8080  MODELS=<folder>  TREE=1 (0 = plain chain drafts)  MMPROJ=<path>
# Further llama-server flags can be added on the command line, e.g. ./run.sh --lora my-adapter.gguf
set -euo pipefail
ROOT=$(dirname "$(readlink -f "$0")"); . "$ROOT/versions.env"; MODELS=${MODELS:-$ROOT/models}
BIN=${LLAMA_BIN:-$ROOT/llama.cpp/build/bin/llama-server}
[[ -x $BIN && -f $MODELS/$TARGET && -f $MODELS/$DRAFT ]] || { echo "not installed yet, run ./install.sh first" >&2; exit 1; }
# trees of 16 to 32 tokens, larger ones only when they are likely to be used; the smaller batch saves VRAM
# 4th number: from 16k to 128k tokens of context more and more trees stop at 8, a further token costs more attention time there
[[ ${TREE:-1} == 0 ]] || export SPEC_TREE_N=32 SPEC_TREE_GROW=0.01,0.5,0.8,0.1
export LLAMA_ARG_BATCH=${LLAMA_ARG_BATCH:-1536}
# the system prompt holds the date: set it once here, or every open chat is read again from the start after midnight
DATE_KW="{\"current_date\":\"$(date +%F)\"}"
EXTRA=()
if [[ -n ${MMPROJ:-} ]]; then
  [[ -f $MMPROJ ]] || { echo "MMPROJ file not found: $MMPROJ" >&2; exit 1; }
  EXTRA+=(--mmproj "$MMPROJ")
fi
exec "$BIN" -m "$MODELS/$TARGET" -ngl 999 -fa on -np 1 -c "${CTX:-262144}" -ctk q8_0 -ctv q8_0 \
  --model-draft "$MODELS/$DRAFT" -ngld 999 --spec-type draft-dflash --spec-draft-n-max "${DMAX:-15}" \
  --jinja --temp 1.0 --top-p 0.95 --top-k 64 --min-p 0 --host 127.0.0.1 --port "${PORT:-8080}" --alias muse-glimmer-1.5-30b \
  "${EXTRA[@]}" --chat-template-kwargs "$DATE_KW" "$@"
