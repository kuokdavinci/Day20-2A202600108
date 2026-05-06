#!/usr/bin/env bash
# Launch native llama-server reading models/active.json.
# Linux + macOS. Windows users: see start-server.ps1.
set -euo pipefail

cd "$(dirname "$0")/.."

MODEL=$(python -c 'import json; print(json.load(open("models/active.json"))["primary_model"])')
THREADS=$(python -c 'import json; hw=json.load(open("hardware.json")); print(hw["cpu"].get("cores_physical") or 4)')
GPU_LAYERS="${LAB_N_GPU_LAYERS:-99}"
PARALLEL="${LAB_PARALLEL:-4}"
CTX="${LAB_N_CTX:-2048}"
PORT="${LAB_PORT:-8081}"

echo "==> Starting native llama-server"
echo "    model     : $MODEL"
echo "    threads   : $THREADS"
echo "    gpu_layers: $GPU_LAYERS"
echo "    parallel  : $PARALLEL"
echo "    ctx       : $CTX"
echo "    listening : http://0.0.0.0:$PORT"
echo

exec /opt/llama-cpp/bin/llama-server \
    -m "$MODEL" \
    --host 0.0.0.0 --port "$PORT" \
    -t "$THREADS" \
    -ngl "$GPU_LAYERS" \
    --parallel "$PARALLEL" \
    --ctx-size "$CTX" \
    --cont-batching \
    --metrics
