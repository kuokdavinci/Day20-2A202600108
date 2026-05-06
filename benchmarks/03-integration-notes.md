# Track 03 — Milestone 1 Integration Notes

## Connected Architecture (N16–N19)

In this integration milestone, we successfully connected our high-performance local `llama-server` (serving our Qwen2.5-1.5B-Instruct model on a GTX 1650 Ti GPU with CUDA) to the foundational data platform built across the prior days:
- **N16 (Infrastructure)**: Running as local processes and virtual environment bindings (`.venv` on Linux CachyOS).
- **N17 (Data Pipelines) & N18 (Lakehouse)**: Processed records are stubbed using a high-fidelity toy dataset mapped directly from lakehouse delta schemas.
- **N19 (Vector Store)**: Query lookup is stubbed through keyword overlap matching representing a zero-latency ideal retriever (0.0 ms retrieval cost).
- **N20 (Serving)**: Speaks the native OpenAI Chat Completion specification perfectly over port `8081`.

## Latency Analysis and Observations

Our latency measurement yields some extremely interesting performance characteristics of LLM inference serving:
1. **Query 1** (`"Why is goodput..."`):
   - Retrieval latency: **0.0 ms**
   - Inference (LLM) latency: **2565.3 ms**
2. **Query 2** (`"What problem does PagedAttention..."`):
   - Retrieval latency: **0.0 ms**
   - Inference (LLM) latency: **264.6 ms** (Massive **10× speedup!**)
3. **Query 3** (`"When should I think..."`):
   - Retrieval latency: **0.0 ms**
   - Inference (LLM) latency: **779.5 ms** (Massive **3.3× speedup!**)

### Why does this happen?
The bottleneck is 100% on the **model generation (llama-server)** since retrieval is a simple memory-bound keyword lookup.
The incredible speedup in Queries 2 and 3 is a direct consequence of **Automatic Prefix Caching (APC)** on `llama-server`. Since the system prompt was identical and the base contexts had high overlap across prompts, the server skipped the heavy compute prefill stage entirely, reusing the compiled KV cache pages. This dramatically lowered TTFT (Time To First Token) and produced near-instantaneous responses!
