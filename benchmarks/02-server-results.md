# Track 02 — llama-server Load Test Results

This file contains the performance metrics and observations for the `llama-server` load test.

## Hardware Configuration
- **Platform**: Linux (Arch Linux / CachyOS)
- **CPU**: Intel i7-10750H (12 cores)
- **GPU/accelerator**: NVIDIA GeForce GTX 1650 Ti (4GB VRAM)
- **Server backend**: Native C++ `llama-server` (CUDA accelerated)

## Performance Summary Table

| Concurrency | RPS | TTFB P50 (ms) | E2E P95 (ms) | E2E P99 (ms) | Failures | Peak Deferred Requests | Peak Active Slots |
|--:|--:|--:|--:|--:|--:|--:|--:|
| 10 | 2.35 | 3100 | 4700 | 5300 | 0 | 6 | 4 / 4 |
| 50 | 2.28 | 7400 | 17000 | 18000 | 0 | 45 | 4 / 4 |

## Key Observations and Analysis

### 1. Throughput Saturation (RPS)
Under both concurrency levels (10 and 50), the overall server throughput saturated at **~2.28 - 2.36 Requests Per Second (RPS)**. This indicates that the server's processing capacity is fully saturated under these workloads on the GTX 1650 Ti GPU, and increasing the number of concurrent users from 10 to 50 does not increase the system's throughput.

### 2. Queueing Delay and Latency Escalation
While throughput remained constant, the latencies increased significantly:
- At **Concurrency 10**, the Median (P50) response time was **3.1 seconds**, and the P99 response time was **5.3 seconds**.
- At **Concurrency 50**, under gradual ramp-up (`-r 1` over 50 seconds), the Median (P50) response time was **7.4 seconds**, and the P99 response time was **18.0 seconds**.

Since `--parallel 4` was used, the server had only 4 active execution slots. At any given time, at most 4 requests were being processed concurrently (as confirmed by `llamacpp:requests_processing = 4.0` in the metrics). 
- At Concurrency 10, the remaining 6 users queued, leading to a maximum of **6 deferred requests**.
- At Concurrency 50, the queue grew extremely long, peaking at **45 deferred requests**. However, because users spawned slowly at 1 user per second, the average queue length over the first 40 seconds was low, meaning that early-stage requests didn't suffer the full queuing delay. This results in a significantly lower median latency of 7.4 seconds compared to the 20.0 seconds measured under rapid user ramping.

### 3. Serving Optimization takeaways
To support higher concurrency without catastrophic latency degradation on this hardware:
- We could increase `--parallel` slots if we had more VRAM, but at 4GB we are highly constrained.
- Implementing dynamic batching helps merge multiple queue requests into a single model evaluation forward pass, which increases overall throughput.
