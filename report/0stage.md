[← Back to Project Overview](../README.md)

# mac8 – Case 1 Baseline: Physical Design Report

**Flow:** OpenLane (SkyWater sky130) | **Target clock:** 4.0 ns (250 MHz) | **Design:** 8x8 unsigned MAC, `Y <= Y + A*B`, 20-bit accumulator

## 1. Summary

The baseline is **physically clean but fails timing** at 4.0 ns in the typical and slow corners. It has only 20 flip-flops (the `Y` register), so the multiplier and the accumulate adder sit in a single combinational path. The fix is pipelining (see Section 8).

| Check | Result |
|---|---|
| DRC (Magic / KLayout / routing) | 0 / 0 / 0 (pass) |
| LVS errors / antenna nets | 0 / 0 (pass) |
| Hold, all corners | Pass |
| Setup, fast corner | Pass (+0.423 ns) |
| Setup, typical corner | **Fail (-1.092 ns)** |
| Setup, slow corner | **Fail (-4.943 ns)** |

## 1a. Requirements compliance

| # | Requirement | Target | Achieved | Status |
|---|---|---|---|---|
| 1 | Clock period / frequency | 4.0 ns (250 MHz) | Typical 5.092 ns (196 MHz); slow ~8.94 ns (~112 MHz); fast ~3.58 ns (~280 MHz) | **NOT MET** (typical, slow); met (fast only) |
| 2 | Setup timing, typical corner | Slack >= 0 | -1.092 ns | **NOT MET** |
| 3 | Setup timing, slow corner | Slack >= 0 | -4.943 ns | **NOT MET** |
| 4 | Setup timing, fast corner | Slack >= 0 | +0.423 ns | MET |
| 5 | Hold timing, all corners | Slack >= 0 | +0.364 / +0.862 / +0.173 ns | MET |
| 6 | DRC (Magic / KLayout / routing) | 0 violations | 0 / 0 / 0 | MET |
| 7 | LVS | 0 errors | 0 | MET |
| 8 | Antenna | 0 violating nets | 0 | MET |
| 9 | Utilization | No target given; 50-70% typical | 69.7% | MET (within typical range) |
| 10 | Area | No target given | 4555.6 µm² synth / 4129.0 µm² placed | Reported only |
| 11 | Power | No target given | 2.719 mW (typical) | Reported only |
| 12 | Functional correctness | Matches `Y <= Y + A*B` | Not shown in this report | **NOT VERIFIED** (needs simulation / gate-level sim) |

**Overall: FAILS** the 4.0 ns timing requirement; all physical sign-off checks (DRC, LVS, antenna) and hold pass.

## 2. Timing

| Corner | Setup slack (ns) | Hold slack (ns) | Implied path delay (ns) | Max freq (approx.) |
|---|---|---|---|---|
| Typical | -1.092 | +0.364 | 5.092 | 196 MHz |
| Slow | **-4.943** | +0.862 | ~8.94 | ~112 MHz |
| Fast | +0.423 | **+0.173** | ~3.58 | ~280 MHz |

- Implied path delay = clock period - setup slack. Max frequency = 1 / delay.
- **Worst setup is the slow corner; worst hold is the fast corner.** Sign-off must meet setup at slow and hold at fast.
- Reported slack is the **worst path per corner** (WNS), not per flop. Each endpoint (`Y[19:0]`) has its own path.
- The resizer added **24 setup buffers and 0 hold buffers** and could not close timing.

## 3. Area

| Metric | Value | Meaning |
|---|---|---|
| Synthesis cell area | 4555.6 µm² | Sum of library cell areas from Yosys; no wires, taps or clock tree |
| of which flip-flops | 425.4 µm² (~9%) | Almost all area is multiplier/adder logic |
| Placed std-cell area | 4129.0 µm² | All cell instances after placement and optimization |
| Core area | 5920.7 µm² | Region where cells are placed (rows) |
| Die area | 7902.3 µm² | Full chip outline = core + border margin |
| Utilization | 69.7% | 4129.0 / 5920.7 |

## 4. Cell and instance counts

| Metric | Value |
|---|---|
| Cells after synthesis | 445 (425 combinational, 20 flip-flops) |
| Placed instances | 586 (20 flip-flops) |

The 141 extra instances after layout are expected from tap cells, clock buffers and timing buffers; the split was not verified from this report.

## 5. Power (typical corner)

| Component | Power | Share |
|---|---|---|
| Combinational | 2.135 mW | ~79% |
| Sequential | 0.316 mW | ~12% |
| Clock | 0.268 mW | ~10% |
| **Total** | **2.719 mW** (internal 1.498 + switching 1.222) | |

Combinational power dominates because of the large multiplier (switching and glitching).

## 6. Physical results

| Metric | Value |
|---|---|
| Wirelength | 8683 µm |
| Setup / hold buffers added | 24 / 0 |

## 7. Open items / caveats

- **Register-to-register setup slack reports `+inf`.** A `Y -> Y` accumulate loop exists, so this should be finite. Likely a path-filter or clock-name issue in the report script; fix it before trusting that row.
- **Buffer locations are unknown.** The report gives only a count. Check `repair_timing` logs, or instances named `rebuffer*` / `split*` in the final netlist.
- **Placed area (4129.0) is lower than synthesis area (4555.6) even though layout adds cells.** Cause not confirmed (resizer downsizing, buffer removal, or measurement differences). Check floorplan/placement logs.
- **Core area is not synthesis area / 0.70** (that would be ~6508 µm²). Check `FP_CORE_UTIL` / `DIE_AREA` in the config.
- **Timing repair likely targets one corner** (typically typical), which would explain why slow is much worse. Unverified.

## 8. Conclusions and next steps

1. **Why it fails:** the single-cycle path `A,B -> 8x8 multiplier -> 20-bit adder -> Y` is too long for 4.0 ns. The 24 buffers did not fix it, which points to a structural cause (path depth) rather than a tuning issue.
2. **Why simple tricks won't work:** registering inputs does not shorten the multiply-add path; useful clock skew can recover at most a few hundred ps against a -1.1 ns (typical) / -4.9 ns (slow) deficit.
3. **Next:** run the **2-stage pipelined design** (4x4 partial products + `mid` add in stage 1; 3-input 20-bit add in stage 2) through the same flow as Case 2 and compare:
   - setup/hold slack in all three corners
   - area (expect +25 flops, 45 total) and power
   - latency (2 cycles) vs throughput (1 per clock)
4. Fix the reg-to-reg report so the `Y -> Y` loop is visible; it will likely become the critical path after pipelining.
5. Decide the sign-off corner; the slow-corner figure (~112 MHz) is the conservative one.
