# `case5_pp4` — 2-Stage 4-Bit Split `mac8` (Stage-1 Enable Gating)

## 1. Overview & Architecture
This design implements a synchronous, unsigned 8-bit Multiply-Accumulate (`mac8`) unit with a 20-bit accumulator (`Y`), active-high synchronous `reset`, and `enable` control using the **SkyWater SKY130** open-source PDK[cite: 2, 3].

* **Pipeline depth:** 2 stages (latency = **2 clock cycles**, throughput = **1 MAC/cycle**)
* **Sequential elements:** **45 flip-flops** (`hhll_r` = 16 bits, `mid_r` = 9 bits, `Y` = 20 bits)

### Stage-by-Stage Breakdown
1. **Stage 1 — 4×4 Partial Products & Enable Gating (`A`, `B`, `enable`, `reset` → `hhll_r`, `mid_r`)**
   * Splits 8-bit inputs into 4-bit nibbles: `a_l = A[3:0]`, `a_h = A[7:4]`, `b_l = B[3:0]`, `b_h = B[7:4]`.
   * Computes four 4×4 unsigned products in parallel: `p_ll`, `p_lh`, `p_hl`, `p_hh` (each 8-bit).
   * Packs the non-overlapping low and high products into a single 16-bit word: `hhll = {p_hh, p_ll}`.
   * Adds the two middle partial products into a 9-bit word: `mid = {1'b0, p_lh} + {1'b0, p_hl}`.
   * Applies control gating in Stage 1 via `go = enable & ~reset`: when `enable = 0` or `reset = 1`, both `hhll_r` and `mid_r` are forced to `0`, so they contribute nothing to `Y` in the next cycle.

2. **Stage 2 — Unconditional Accumulation (`hhll_r`, `mid_r`, `Y` → `Y`)**
   * Removes the enable mux from all 20 accumulator flip-flops.
   * On every rising clock edge:
     * If `reset = 1`: `Y <= 20'd0`
     * Else: `Y <= Y + {4'd0, hhll_r} + {7'd0, mid_r, 4'd0}`

### Why It Differs from `mac8_pp3`
In `mac8_pp3` (46 flops), `enable` is registered into an `en1` flip-flop and used to enable all 20 `Y` flip-flops in Stage 2. In `case5_pp4` (45 flops), moving enable gating into Stage 1 removes:
* the `en1` flip-flop (`46 → 45` flops), and
* the 20 enable multiplexers on the `Y` accumulator register,

at the cost of 25 AND gates in Stage 1. The net effect is a **noticeable drop in area, wirelength, and power**, with a slight increase in critical path delay[cite: 1].

---

## 2. Functional Verification (`tb/case5_pp4/mac8_tb.v`)
The self-checking testbench (`tb_lat2`) models the 2-cycle latency reference pipeline (`q1_p`, `q1_en`, `m_Y`) and checks `Y` on every rising clock edge. It verifies:
* **Reset behavior:** `reset = 1` clears the pipeline and takes priority over `enable = 1`.
* **Hold operation:** `enable = 0` leaves `Y` unchanged even when `A` and `B` toggle.
* **Directed & boundary cases:** `0×77`, `77×0`, `255×1`, `1×255`, `255×255` (`65025`), and multi-step accumulation sequences followed by pipeline drain.
* **Full throughput:** 16 back-to-back cycles (`enable = 1`) confirming 1 MAC/cycle with no stalls.
* **Enable-toggle stress:** Alternating `enable` with changing operands (`50×50`, `200×200`, `7×9`, `255×255`) to catch pipeline-alignment bugs.
* **Randomized testing:** **3,000** random cycles covering random `reset` (~2% rate), `enable`, `A`, and `B` (exceeds the ≥ 1,000 requirement)[cite: 3].

---

## 3. Synthesis, Layout & Signoff Results

| Item | Value |
|---|---|
| Clock period | 4.0 ns (250 MHz target) |
| Cells after synthesis (total / combinational / flip-flops) | 492 / 447 / 45 |
| Cell area after synthesis | 4997.2928 µm² (flip-flops: 957.168 µm²) |
| Placed instances after layout (flip-flops) | 677 (45) |
| Standard-cell / core / die area | 5166.2 / 6643.9 / 8572.0 µm² |
| Utilization | 77.8% |
| Setup slack (typical / slow / fast) | +0.292 / −2.348 / +1.351 ns |
| Setup slack register-to-register (typical) | +0.936 ns |
| Hold slack (typical / slow / fast) | +0.346 / +0.725 / +0.160 ns |
| Critical delay / max frequency (typical) | 3.708 ns / 270 MHz |
| Power typical: total (internal + switching) | 1.908 mW (1.275 mW + 0.633 mW) |
| Power split | Sequential 0.555 mW, Combinational 0.884 mW, Clock 0.469 mW |
| Setup / hold buffers added | 41 / 0 |
| Wirelength | 9236 µm |
| DRC (Magic / KLayout / routing) | 0 / 0 / 0 |
| LVS errors / antenna nets | 0 / 0 |[cite: 1]

---

## 4. Comparison: `mac8_pp3` vs. `case5_pp4`

| Metric | `mac8_pp3` | `case5_pp4` | Delta |
|---|---|---|---|
| Synthesis cells (total / comb / flops) | 517 / 471 / 46 | 492 / 447 / 45 | −25 cells (−1 flop) |
| Synthesis cell area (µm²) | 5370.1504 | 4997.2928 | −372.86 µm² (−6.9%) |
| Placed instances (layout) | 713 | 677 | −36 instances |
| Std-cell / Core / Die area (µm²) | 5561.6 / 7098.1 / 9134.6 | 5166.2 / 6643.9 / 8572.0 | −395.4 / −454.2 / −562.6 µm² |
| Utilization | 78.4% | 77.8% | −0.6% |
| Setup slack (typ / slow / fast) | +0.342 / −2.325 / +1.393 ns | +0.292 / −2.348 / +1.351 ns | −0.050 / −0.023 / −0.042 ns |
| Setup slack reg-to-reg (typ) | +0.687 ns | +0.936 ns | **+0.249 ns** |
| Hold slack (typ / slow / fast) | +0.328 / +0.577 / +0.151 ns | +0.346 / +0.725 / +0.160 ns | +0.018 / +0.148 / +0.009 ns |
| Critical delay / $f_{max}$ (typ) | 3.658 ns / 273 MHz | 3.708 ns / 270 MHz | +0.050 ns / −3 MHz |
| Total power (typ) | 2.422 mW | 1.908 mW | **−0.514 mW (−21.2%)** |
| Power split (seq / comb / clk) | 0.621 / 1.392 / 0.409 mW | 0.555 / 0.884 / 0.469 mW | −0.066 / −0.508 / +0.060 mW |
| Setup / hold buffers added | 50 / 0 | 41 / 0 | −9 setup buffers |
| Wirelength | 10,720 µm | 9,236 µm | **−1,484 µm (−13.8%)** |[cite: 1]

---

## 5. Timing, Power & Physical Analysis
* **Timing:**
  * Typical setup slack is **+0.292 ns** (`3.708 ns` critical delay, `270 MHz`), meeting the `4.0 ns` / `250 MHz` target.
  * Register-to-register typical setup slack improved substantially over `mac8_pp3` (`+0.687 ns → +0.936 ns`) because removing the enable mux from `Y` shortened the Stage-2 internal path.
  * Hold slack is positive across **all three corners** (`+0.346 / +0.725 / +0.160 ns`) with **0 hold buffers** inserted.
  * Slow-corner setup still violates (`−2.348 ns`), which is the only unmet constraint.
* **Power:**
  * Total power drops **21.2%** (`2.422 → 1.908 mW`), bringing the design comfortably under the `2.0 mW` assignment limit[cite: 1, 6].
  * Most of the savings come from **combinational power** (`1.392 → 0.884 mW`, −0.508 mW) and **sequential power** (`0.621 → 0.555 mW`) due to zeroing `hhll_r`/`mid_r` earlier, removing the 20 enable muxes on `Y`, and needing fewer setup buffers (`50 → 41`). Clock power rises slightly (`0.409 → 0.469 mW`).
* **Physical Design:**
  * Die area (`8572.0 µm²`) is well inside the `10,000 µm²` limit at `77.8%` utilization[cite: 1, 6].
  * Wirelength drops by **1,484 µm** (`10,720 → 9,236 µm`), reflecting cleaner routing around the accumulator register.
  * Signoff is completely clean: **0** Magic DRC, **0** KLayout DRC, **0** routing DRC, **0** LVS errors, and **0** antenna violations[cite: 1].

---

## 6. Assignment Constraint Verification (Met vs. Not Met)

| Constraint | Target | `case5_pp4` Result | Status |
|---|---|---|---|
| Area (Synthesis / Std-cell / Core / Die) | ≤ 10,000 µm² | 4997.29 / 5166.2 / 6643.9 / 8572.0 µm² | **MET** |
| Critical Path Delay ($T_{clk}$, typical) | ≤ 4.0 ns | 3.708 ns | **MET** |
| Maximum Frequency ($f_{clk}$, typical) | ≥ 250 MHz | 270 MHz | **MET** |
| Total Power (typical) | ≤ 2.0 mW | 1.908 mW | **MET** |
| Setup Slack (typical / fast / reg-to-reg) | ≥ 0 ns | +0.292 / +1.351 / +0.936 ns | **MET** |
| Setup Slack (slow corner) | ≥ 0 ns | −2.348 ns | **NOT MET** |
| Hold Slack (typical / slow / fast) | ≥ 0 ns | +0.346 / +0.725 / +0.160 ns | **MET** |
| DRC Violations (Magic / KLayout / Routing) | 0 | 0 / 0 / 0 | **MET** |
| LVS Verification & Antenna Nets | PASS (0 errors) | 0 LVS errors / 0 antenna nets | **MET** |[cite: 1, 6, 8]

### Quick Takeaway
* **Met:** Meets all primary target constraints at the typical corner—area (`8572.0 µm²`), power (`1.908 mW`), frequency (`270 MHz`), hold timing at all corners, and full DRC/LVS/antenna signoff.
* **Not Met:** Fails setup timing at the **slow PVT corner** (`−2.348 ns`). Closing slow-corner setup at 250 MHz would require relaxing the clock period, additional pipelining, or further physical/synthesis optimization.
