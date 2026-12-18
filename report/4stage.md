# Case 3: 4-Stage Pipelined 8-bit Unsigned MAC (`mac8`)

## Design Overview

This design implements a synchronous, 4-stage pipelined 8-bit unsigned Multiply-Accumulate (MAC) unit targeting the **SkyWater SKY130** open-source PDK. It preserves the exact top-level port interface and functional behavior of the baseline design while breaking the multiplication and accumulation into four registered stages:

- **Stage 1 (Input Registration):** Samples inputs `A`, `B`, and `enable` into registers `a_r`, `b_r`, and `en1`.
- **Stage 2 (Partial Product Generation):** Computes two 8×4-bit partial products (`a_r * b_r[3:0]` and `a_r * b_r[7:4]`) and registers them as 12-bit values (`pp0_r`, `pp1_r`), forwarding `en2`.
- **Stage 3 (Partial Product Addition):** Aligns and sums the partial products (`{4'b0, pp0_r} + {pp1_r, 4'b0}`) into a registered 16-bit product (`p_r`), forwarding `en3`.
- **Stage 4 (Accumulation):** Accumulates `Y <= Y + p_r` when the delayed `en3` signal is high.

- **Latency:** 4 clock cycles from input to `Y`
- **Throughput:** 1 MAC operation per clock cycle
- **Reset:** Synchronous, active-high (`reset` clears `Y` and flushes `en1`–`en3`)

---

## Synthesis & Layout Results

| Item | Value |
|---|---|
| Clock period | 4.0 ns |
| Cells after synthesis (total / combinational / flip-flops) | 579 / 500 / 79 |
| Cell area after synthesis | 6235.9808 µm² (flip-flops 1680.3616 µm²) |
| Placed instances after layout (flip-flops) | 799 (79) |
| Standard-cell / core / die area | 6696.4 / 8175.3 / 10433.6 µm² |
| Utilization | 81.9% |
| Setup slack typical / slow / fast | +0.499 / -2.772 / +1.786 ns |
| Setup slack register-to-register (typical) | +0.499 ns |
| Hold slack typical / slow / fast | +0.284 / +0.467 / +0.118 ns |
| Critical delay / max frequency (typical) | 3.501 ns / 286 MHz |
| Power typical: total (internal + switching) | 3.667 mW (2.396 + 1.271) |
| Power split | Sequential 1.186 mW, Combinational 1.598 mW, Clock 0.882 mW |
| Setup / hold buffers added | 61 / 0 |
| Wirelength | 12652 µm |
| DRC Magic / KLayout / routing DRC | 0 / 0 / 0 |
| LVS errors / antenna nets | 0 / 0 |

---

## Assignment Constraint & Target Comparison

Comparison of **Case 3** against the requirements specified in **ELL7301/ELL734 Assignment 2** (Sections 5 & 13):

| Metric | Target | Case 3 (Actual) | Status | Notes |
|---|---|---|---|---|
| **Area (µm²)** | ≤ 10,000 | 6,236.0 (synth) / 6,696.4 (std-cell) / 8,175.3 (core) / 10,433.6 (die) | **MET** (core/std-cell/synth) / **FAIL** (die) | Meets target for synthesis, standard-cell, and core area. Die area exceeds 10,000 µm² by 433.6 µm² (4.3%) due to I/O pad/border overhead. |
| **Critical delay (ns)** | ≤ 4.0 | 3.501 (typical) | **MET** | Leaves ~0.5 ns of timing headroom at the typical corner. |
| **Frequency (MHz)** | ≥ 250 | 286 (typical) | **MET** | Exceeds target by 36 MHz (+14.4%). |
| **Power (mW)** | ≤ 2.0 | 3.667 (typical) | **FAIL** | Exceeds target by 1.667 mW (+83.4%). Driven up by sequential (1.186 mW) and clock (0.882 mW) power from 79 flip-flops and 61 setup buffers. |
| **Setup slack (ns)** | ≥ 0 | +0.499 (typ) / -2.772 (slow) / +1.786 (fast) | **MET** (typ/fast) / **FAIL** (slow) | Passes typical and fast corners, but fails signoff at the slow corner by 2.772 ns. |
| **Hold slack (ns)** | ≥ 0 | +0.284 (typ) / +0.467 (slow) / +0.118 (fast) | **MET** | Passes cleanly across all three corners with 0 hold buffers needed. |
| **DRC violations** | 0 | 0 / 0 / 0 (Magic / KLayout / routing) | **MET** | Clean physical verification. |
| **LVS** | PASS | PASS (0 LVS errors, 0 antenna nets) | **MET** | Clean netlist-to-layout match. |

---

## Analysis & Key Takeaways

### What Passed
- **Typical-Corner Timing:** Achieves a 3.501 ns critical path delay (286 MHz max frequency) with +0.499 ns setup slack against the 4.0 ns target.
- **Hold Timing:** Clean across all PVT corners (typical: +0.284 ns, slow: +0.467 ns, fast: +0.118 ns) with **0 hold buffers** required.
- **Physical Signoff:** Passes Magic DRC, KLayout DRC, routing DRC, LVS, and antenna checks with zero violations.
- **Standard-Cell & Core Area:** Synthesis cell area (6,236.0 µm²), placed standard-cell area (6,696.4 µm²), and core area (8,175.3 µm²) all stay comfortably under 10,000 µm².

### What Fell Short
1. **Power (3.667 mW vs. ≤ 2.0 mW):** Splitting the pipeline into 4 stages increased the flip-flop count to 79 and forced the tool to insert 61 setup buffers. This pushed sequential power to 1.186 mW, clock power to 0.882 mW, and combinational power to 1.598 mW—totaling 83.4% above the 2 mW limit.
2. **Slow-Corner Setup Timing (-2.772 ns):** While the typical and fast corners close timing comfortably, the worst-case slow corner misses the 4.0 ns period by 2.772 ns.
3. **Die Area (10,433.6 µm² vs. ≤ 10,000 µm²):** At 81.9% utilization, the core area fits within budget, but adding the die boundary/border pushes the total die area 433.6 µm² over the 10,000 µm² threshold.
