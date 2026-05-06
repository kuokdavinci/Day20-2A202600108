# Reflection — Lab 20 (Personal Report)

> **Đây là báo cáo cá nhân.** Mỗi học viên chạy lab trên laptop của mình, với spec của mình. Số liệu của bạn không so sánh được với bạn cùng lớp — chỉ so sánh **before vs after trên chính máy bạn**. Grade rubric tính theo độ rõ ràng của setup + tuning của bạn, không phải tốc độ tuyệt đối.

---

**Họ Tên:** Lê Trung Anh Quốc
**Cohort:** A20-K1-2A202600108
**Ngày submit:** 06/05/2026
---

## 1. Hardware spec (từ `00-setup/detect-hardware.py`)

- **OS:** _Linux (Arch Linux / CachyOS)_
- **CPU:** _Intel(R) Core(TM) i7-10750H CPU @ 2.60GHz_
- **Cores:** _12 physical / 12 logical_
- **CPU extensions:** _AVX2_
- **RAM:** _15.4 GB_
- **Accelerator:** _NVIDIA GeForce GTX 1650 Ti (4GB VRAM)_
- **llama.cpp backend đã chọn:** _CUDA_
- **Recommended model tier:** _Qwen2.5-1.5B-Instruct (Q4_K_M)_

**Setup story** (≤ 80 chữ): để biên dịch llama-cpp-python với CUDA trên Arch Linux, trình biên dịch mặc định GCC 16 bị xung đột với nvcc (CUDA Toolkit). Giải pháp là cài đặt GCC 14 (`sudo pacman -S gcc14`) và truyền cờ `CMAKE_CUDA_HOST_COMPILER=/usr/bin/g++-14` để tương thích. Ngoài ra, phát hiện và cấu hình native `llama-server` đã tối ưu hóa tại `/opt/llama-cpp/bin/llama-server` giúp kích hoạt hoàn hảo metrics.

---

## 2. Track 01 — Quickstart numbers (từ `benchmarks/01-quickstart-results.md`)

> Paste bảng từ `benchmarks/01-quickstart-results.md` xuống đây (auto-generated bởi `python 01-llama-cpp-quickstart/benchmark.py`).

| Model | Load (ms) | TTFT P50/P95 (ms) | TPOT P50/P95 (ms) | E2E P50/P95/P99 (ms) | Decode rate (tok/s) |
|---|--:|--:|--:|--:|--:|
| qwen2.5-1.5b-instruct-q4_k_m.gguf (Q4_K_M) | 1472 | 46 / 62 | 10.0 / 10.2 | 674 / 679 / 680 | 99.9 |
| qwen2.5-1.5b-instruct-q2_k.gguf (Q2_K) | 744 | 48 / 53 | 10.8 / 11.0 | 732 / 740 / 740 | 92.2 |

**Một quan sát** (≤ 50 chữ): Trên GPU GTX 1650 Ti, Q4_K_M giải mã nhanh hơn một chút (~100 tok/s so với ~92 tok/s của Q2_K) và độ chính xác/chất lượng câu trả lời cao hơn hẳn. Do đó Q4_K_M là lựa chọn tối ưu tuyệt đối.

---

## 3. Track 02 — llama-server load test

> Chạy 2 lần locust ở concurrency 10 và 50, paste tóm tắt bên dưới.

| Concurrency | Total RPS | TTFB P50 (ms) | E2E P95 (ms) | E2E P99 (ms) | Failures |
|--:|--:|--:|--:|--:|--:|
| 10 | 2.35 | 3100 | 4700 | 5300 | 0 |
| 50 | 2.28 | 7400 | 17000 | 18000 | 0 |

**KV-cache observation** (từ `record-metrics.py`): peak `llamacpp:kv_cache_usage_ratio` ở concurrency 50 = _N/A (không được expose ở bản llama-server này)_, nghĩa là mặc dù không xem được tỉ lệ KV Cache cụ thể, ta thấy lượng request queued (`requests_deferred`) tăng lên đáng kể. 

Đặc biệt, ở concurrency 50 với tốc độ ramp-up chậm hơn (`-r 1`), độ trễ Median P50 cải thiện đáng kể xuống còn **7.4 giây** (so với **20 giây** khi ramp-up nhanh `-r 5`). Điều này là do hệ thống có nhiều thời gian hơn để giải quyết các request trước khi toàn bộ 50 user đồng loạt gửi tải, giúp giảm áp lực hàng đợi (queueing pressure) trong phần lớn thời gian chạy thử nghiệm. Tuy nhiên, RPS vẫn kẹt ở ngưỡng bão hòa phần cứng là **~2.28 - 2.36 RPS**.

---

## 4. Track 03 — Milestone integration

- **N16 (Cloud/IaC):** _stub: localhost only_
- **N17 (Data pipeline):** _stub: in-memory dict_
- **N18 (Lakehouse):** _stub: in-memory delta schemas_
- **N19 (Vector + Feature Store):** _stub: TOY_DOCS keyword matching_

**Nơi tốn nhiều ms nhất** trong pipeline (đo bằng `time.perf_counter` trong `pipeline.py`):

- embed: _0.0 ms (được tích hợp hoặc bypass qua keyword matching)_
- retrieve: _0.0 ms (toy matching từ bộ nhớ trong)_
- llama-server: _2565.3 ms (ở query đầu tiên khi chưa có cache)_

**Reflection** (≤ 60 chữ): bottleneck nằm hoàn toàn ở llama-server (99.9% thời gian). Ở các query tiếp theo, nhờ cơ chế Prefix Caching tự động của llama-server giúp lưu lại KV cache của system prompt, thời gian tạo giảm mạnh xuống chỉ còn 264.6 ms (nhanh gấp 10 lần!). Kết quả hoàn toàn khớp với kỳ vọng lý thuyết.

---

## 5. Bonus — The single change that mattered most

> **Most important section.** Pick **một** thay đổi từ bonus track (build flag, thread sweep, quant pick, GPU offload, KV-cache quantization, speculative decoding, bất cứ challenge nào trong `BONUS-llama-cpp-optimization/CHALLENGES.md`) đã tạo ra speedup lớn nhất trên máy bạn.

**Change:** _Biên dịch thư viện với backend CUDA (`-DGGML_CUDA=on` và cấu hình host compiler GCC 14 tương thích) và thực hiện offload hoàn toàn 100% các layer của model lên GPU GTX 1650 Ti (`-ngl 99`)._

**Before vs after** (paste 2-3 dòng từ sweep output):

```
before (chỉ chạy CPU-only): ~10.2 tokens/s
after (offload full 29 GPU layers với CUDA): 100.1 tokens/s
speedup: ~9.8×
```

**Tại sao nó work** (1–2 đoạn ngắn — đây là phần grader đọc kỹ nhất):

Sự khác biệt khổng lồ này nằm ở bản chất kiến trúc phần cứng và băng thông bộ nhớ (memory bandwidth). Các mô hình LLM thuộc lớp Autoregressive Decode cực kỳ khát băng thông bộ nhớ vì phải load lại toàn bộ trọng số của mô hình từ RAM cho mỗi token sinh ra. 
* Khi chạy CPU-only, tốc độ bị giới hạn nghiêm trọng bởi băng thông RAM DDR4 của CPU (chỉ đạt tối đa ~40-50 GB/s).
* Khi kích hoạt CUDA và chuyển mô hình sang VRAM của GTX 1650 Ti, băng thông bộ nhớ tăng vọt lên mức tối đa của chuẩn GDDR6 (đạt tới **192 GB/s**, nhanh gấp 4-5 lần RAM CPU) đồng thời tận dụng hàng ngàn nhân CUDA xử lý song song các phép toán ma trận cực kỳ tối ưu. Sự kết hợp này mang lại mức tăng tốc ấn tượng lên đến **~9.8×** cho tác vụ giải mã.

---

## 6. (Optional) Điều ngạc nhiên nhất

_(1–2 câu — không bắt buộc, nhưng người grader đọc tất cả)_

Điều ngạc nhiên nhất là khi thay đổi tốc độ ramp-up (`-r`) từ 5 xuống 1 ở Concurrency 50, độ trễ Median (P50) giảm mạnh từ 20 giây xuống còn 7.4 giây, dù tổng lưu lượng RPS vẫn bão hòa ở mức ~2.3 RPS. Điều này trực quan hóa cực kỳ rõ nét mô hình toán học của Queueing Delay dưới tải cao.

---

## 7. Self-graded checklist

- [ ] `hardware.json` đã commit
- [ ] `models/active.json` đã commit (hoặc paste path snapshot vào section 1)
- [ ] `benchmarks/01-quickstart-results.md` đã commit
- [ ] `benchmarks/02-server-results.md` (hoặc CSV từ `record-metrics.py`) đã commit
- [ ] `benchmarks/bonus-*.md` đã commit (ít nhất 1 sweep)
- [ ] Ít nhất 6 screenshots trong `submission/screenshots/` (xem `submission/screenshots/README.md`)
- [ ] `make verify` exit 0 (chạy ngay trước khi push)
- [ ] Repo trên GitHub ở chế độ **public**
- [ ] Đã paste public repo URL vào VinUni LMS

---

**Quan trọng:** repo phải **public** đến khi điểm được công bố. Nếu private, grader không xem được → 0 điểm.
