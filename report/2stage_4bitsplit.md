# 8-Bit 2-Stage Pipelined MAC (`mac8`) — Design & Implementation Report

## 1. Design Overview

The `mac8` module implements an 8-bit × 8-bit Multiply-Accumulate (MAC) unit with a 20-bit accumulator (`Y`), pipelined across **2 stages** to achieve a **latency of 2 clock cycles** and a **throughput of 1 result per clock**.

### Architecture (4-Bit Split)
Instead of performing a direct 8×8 multiplication followed by accumulation, the operands are split into 4-bit upper and lower nibbles:

$$A \times B = (a_l b_l) + 16(a_l b_h + a_h b_l) + 256(a_h b_h)$$

* **Stage 1 (Partial Products & Pre-Addition):**
  * Computes four 4×4 partial products: `p_ll`, `p_lh`, `p_hl`, and `p_hh`.
  * Because `p_ll` (bits `[7:0]`) and `p_hh` (bits `[15:8]`) do not overlap, they are concatenated into a single 16-bit register: `hhll_r = {p_hh, p_ll}`.
  * The two middle terms are added early into a single 9-bit register: `mid_r = p_lh + p_hl`.
* **Stage 2 (3-Operand Accumulation):**
  * Computes `Y <= Y + hhll_r + (mid_r << 4)`.
  * Reducing the final addition from 5 operands to 3 operands shortens the carry chain and lowers the combinational logic depth in the accumulation stage.
* **Flip-Flop Count:**
  * `hhll_r` (16) + `mid_r` (9) + `en1` (1) + `Y` (20) = **46 flip-flops** (exact match with the synthesis and layout reports).

> **Note on Provided RTL Snippet:** The pasted code cuts off inside the `always` block after `end else`. Also, `hhll_r` and `mid_r` do not need to be reset if gated properly by `en1` on Stage 2, which saves reset routing overhead while keeping power and area tight.

---

## 2. Physical Implementation Summary

| Metric | Value | Notes |
| :--- | :--- | :--- |
| **Target Clock Period** | `4.0 ns` (250 MHz) | Typical-corner target met |
| **Synthesis Cells (Total / Comb / FF)** | `517 / 471 / 46` | Matches RTL FF count (`46`) |
| **Synthesis Cell Area** | `5370.1504 µm²` | FFs occupy `978.4384 µm²` (~18.2%) |
| **Placed Instances (Post-Layout)** | `713` (`46` FFs) | Includes buffers, tap cells, fill/tie cells, etc. |
| **Area (Std-Cell / Core / Die)** | `5561.6 / 7098.1 / 9134.6 µm²` | Compact footprint |
| **Core Utilization** | `78.4 %` | High density; little spare margin |
| **Setup Slack (Typ / Slow / Fast)** | `+0.342 / -2.325 / +1.393 ns` | **Fails Slow corner** |
| **Setup Slack Reg-to-Reg (Typ)** | `+0.687 ns` | I/O delays eat ~`0.345 ns` of the critical path |
| **Hold Slack (Typ / Slow / Fast)** | `+0.328 / +0.577 / +0.151 ns` | **Passes all corners** |
| **Critical Delay / Fmax (Typ)** | `3.658 ns / 273 MHz` | Driven by I/O-to-reg or reg-to-I/O path |
| **Power (Typ): Total** | `2.422 mW` | Internal: `1.529 mW` (63.1%), Switching: `0.893 mW` (36.9%) |
| **Power Breakdown** | Comb: `1.392 mW` / Seq: `0.621 mW` / Clk: `0.409 mW` | Combinational logic dominates (57.5%) |
| **Buffers Added (Setup / Hold)** | `50 / 0` | Heavy setup fixing; zero hold fixes needed |
| **Total Wirelength** | `10,720 µm` | ~`10.72 mm` |
| **DRC (Magic / KLayout / Routing)** | `0 / 0 / 0` | Clean |
| **LVS / Antenna Errors** | `0 / 0` | Signoff clean |

---

## 3. Pass / Fail Checklist (Conditions Met vs. Not Met)

### ✅ Conditions Met
| Category | Condition | Report Value | Status |
| :--- | :--- | :--- | :--- |
| **Setup Timing (Typical)** | Slack ≥ 0 ns at 4.0 ns clock | `+0.342 ns` (reg-to-reg: `+0.687 ns`) | **PASS** |
| **Setup Timing (Fast)** | Slack ≥ 0 ns at 4.0 ns clock | `+1.393 ns` | **PASS** |
| **Hold Timing (All Corners)** | Slack ≥ 0 ns (Typ / Slow / Fast) | `+0.328 / +0.577 / +0.151 ns` | **PASS** |
| **Target Frequency (Typical)** | Fmax ≥ 250 MHz | `273 MHz` (`3.658 ns` critical delay) | **PASS** |
| **DRC (Physical Rules)** | Magic / KLayout / Routing = 0 | `0 / 0 / 0` | **PASS** |
| **LVS** | Netlist matches layout (0 errors) | `0` | **PASS** |
| **Antenna Check** | Antenna violations = 0 | `0` | **PASS** |
| **RTL Flip-Flop Match** | Synth & layout FFs = 46 | `46 / 46` | **PASS** |
| **Hold Fixing Overhead** | Minimal hold buffers needed | `0` hold buffers added | **PASS** |

### ❌ Conditions Not Met
| Category | Condition | Report Value | Gap / Issue |
| :--- | :--- | :--- | :--- |
| **Setup Timing (Slow Corner)** | Slack ≥ 0 ns at 4.0 ns clock | `-2.325 ns` | **FAIL** — ~`2.325 ns` too slow; max safe slow-corner freq is ~`158 MHz` (`6.325 ns` period) |
| **Multi-Corner Setup Closure** | Setup met across all corners | Typ/Fast pass, Slow fails | **FAIL** — cannot sign off at 250 MHz under worst-case (slow) conditions |

### ⚠️ Marginal / Needs Attention (Not Hard Failures)
* **High Core Utilization (`78.4%`):** Typical target utilization for clean routing margin is around `60–70%`. At `78.4%`, the layout leaves limited room for future ECOs or congestion relief.
* **Setup Buffering Overhead (`50` buffers):** While it helped close typical timing, inserting `50` setup buffers increased cell count (from `517` to `713`), area, and internal power (`1.529 mW`).
* **I/O Path Timing Penalty (`0.345 ns`):** Register-to-register typical slack is `+0.687 ns`, while overall slack drops to `+0.342 ns`, meaning external/unregistered I/O paths eat over half of the available timing margin.

---

## 4. Analysis of Results

### Timing Analysis
* **Typical & Fast Corners Pass:** At typical corner, the design meets the `4.0 ns` (250 MHz) constraint with `+0.342 ns` setup slack, reaching a maximum frequency of **273 MHz**. Hold timing is comfortably met across all corners (`+0.151 ns` worst-case at Fast).
* **Slow Corner Violation:** Setup slack is **`-2.325 ns`** at the slow corner, meaning the worst-case delay is `6.325 ns` (~158 MHz). If signoff requires closing timing at the slow corner, this design cannot run at 250 MHz without architectural changes or relaxed constraints.
* **I/O Bottleneck:** The typical *register-to-register* setup slack is **`+0.687 ns`**, which is significantly better than the overall typical setup slack of **`+0.342 ns`**. This indicates that **unregistered inputs/outputs (or tight external I/O delay constraints)** are limiting the critical path by `0.345 ns`.
* **Setup Buffering:** The tool inserted **50 setup buffers** and **0 hold buffers**. This confirms the tool worked aggressively to meet the 4.0 ns target, contributing to the cell count jump from `517` to `713` and increasing area/power.

### Area & Utilization
* **High Utilization (78.4%):** A utilization of ~78% is fairly aggressive. Combined with `50` setup buffers, this leaves limited routing slack, which can worsen congestion and wire delay if the design is scaled up or integrated into a larger SoC.
* **Sequential Efficiency:** Flip-flops account for only **18.2%** of synthesized cell area (`978.4 / 5370.2 µm²`), showing that the 4-bit split architecture keeps register overhead low.

### Power Analysis
* **Combinational Dominance:** Combinational logic consumes `1.392 mW` (~57.5% of total power), while sequential logic (`0.621 mW`, 25.6%) and clock (`0.409 mW`, 16.9%) make up the rest.
* Internal power (`1.529 mW`) is higher than switching power (`0.893 mW`), which is typical for standard-cell arithmetic designs with significant buffering (`50` setup buffers) and glitching in combinational multiplier trees.

### Physical Verification (Signoff)
* **DRC, LVS, and Antenna checks are completely clean (`0` errors across Magic, KLayout, routing, LVS, and antenna).** The layout is manufacturable as-is from a physical rules perspective.

---

## 5. Suggested Improvements

1. **Relax Slow-Corner Frequency or Re-pipeline:**
   * If slow-corner timing closure is required, either lower the target clock to ~`6.5 ns` (~150 MHz) or add a pipeline stage (e.g., register the 4×4 partial products before adding `mid_r`, or split the 20-bit 3-operand accumulator).
2. **Isolate I/O Paths:**
   * Registering `A`, `B`, or checking the `input_delay` / `output_delay` constraints will reclaim the `0.345 ns` gap between overall slack (`+0.342 ns`) and reg-to-reg slack (`+0.687 ns`).
3. **Reduce Utilization:**
   * Dropping core utilization from `78.4%` to ~`60–65%` will give the router more room, potentially reducing the `10,720 µm` wirelength and lowering the need for setup buffering.
