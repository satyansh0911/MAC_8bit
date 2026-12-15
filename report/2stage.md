[README.md](https://github.com/user-attachments/files/36383071/README.md)
# mac8-sky130

8x8 unsigned multiply-accumulate (MAC) unit taken through the OpenLane RTL-to-GDS flow on the SkyWater sky130 process, comparing an unpipelined baseline against a pipelined version.

```
Y <= Y + A * B        (A, B: 8-bit unsigned, Y: 20-bit accumulator)
```

**Target clock:** 4.0 ns (250 MHz)

## Design variants

| Variant | Description | Flip-flops |
|---|---|---|
| Baseline | Unpipelined: `A,B -> 8x8 multiplier -> 20-bit adder -> Y` in one cycle | 20 |
| 3-stage | Pipelined version (RTL details not documented here) | 54 |

> A 2-stage design (4x4 split, enable applied in stage 1, 45 flops, latency 2) also exists in RTL. Its flow results are not included yet.

### Background: the 4-bit split used by the pipelined designs

```
A x B = hh*2^8 + (lh + hl)*2^4 + ll
```

Each operand is split into high and low nibbles, giving four 4x4 partial products (max 225 each, 8 bits). `{hh, ll}` is concatenated into one 16-bit word at no adder cost, and `lh + hl` is pre-added into a 9-bit `mid` term, so the final stage is a 3-input add into `Y`.

## Results (typical corner unless stated)

### Timing

| Metric | Baseline | 3-stage |
|---|---|---|
| Setup slack, typical | -1.092 ns | **+0.123 ns** |
| Setup slack, slow | -4.943 ns | -3.375 ns |
| Setup slack, fast | +0.423 ns | +1.470 ns |
| Hold slack, typical / slow / fast | +0.364 / +0.862 / +0.173 ns | +0.286 / +0.538 / +0.120 ns |
| Critical delay | 5.092 ns | 3.877 ns |
| Max frequency | 196 MHz | 258 MHz |
| Reg-to-reg setup slack | +inf (reporting issue) | +0.123 ns |

### Area

| Metric | Baseline | 3-stage |
|---|---|---|
| Cells after synthesis (total / comb / FF) | 445 / 425 / 20 | 519 / 465 / 54 |
| Synthesis cell area | 4555.6 um2 | 5499.0 um2 |
| Flip-flop area | 425.4 um2 | 1148.6 um2 |
| Placed instances | 586 | 707 |
| Std-cell / core / die area | 4129.0 / 5920.7 / 7902.3 um2 | 5402.7 / 7214.4 / 9328.7 um2 |
| Utilization | 69.7% | 74.9% |

### Power (typical)

| Metric | Baseline | 3-stage |
|---|---|---|
| Total | 2.719 mW | 3.097 mW |
| Sequential | 0.316 mW | 0.772 mW |
| Combinational | 2.135 mW | 1.880 mW |
| Clock | 0.268 mW | 0.445 mW |

### Physical

| Metric | Baseline | 3-stage |
|---|---|---|
| Setup / hold buffers added | 24 / 0 | 43 / 0 |
| Wirelength | 8683 um | 9581 um |
| DRC (Magic / KLayout / routing) | 0 / 0 / 0 | 0 / 0 / 0 |
| LVS errors / antenna nets | 0 / 0 | 0 / 0 |

## Requirements status

| Requirement | Baseline | 3-stage |
|---|---|---|
| 4.0 ns, typical corner | Not met | Met (thin margin) |
| 4.0 ns, fast corner | Met | Met |
| 4.0 ns, slow corner | Not met | **Not met** |
| Hold, all corners | Met | Met |
| DRC / LVS / antenna | Met | Met |
| Functional correctness | Not verified | Not verified |

## Key takeaways

- Pipelining turned the typical corner from failing (-1.092 ns) to passing (+0.123 ns): critical delay -24%, max frequency +32% (196 to 258 MHz).
- Cost: +20.7% synthesis area (34 extra flops), +13.9% total power, +5 points utilization.
- Combinational power dropped (2.135 to 1.880 mW) while sequential and clock power rose.
- Typical-corner margin is only +0.123 ns (about 3%), so it is fragile.
- **The slow corner still fails by 3.4 ns** (about 136 MHz achievable). Slow-corner sign-off at 250 MHz needs further work.

## Terminology

- **Setup slack** = required time - arrival time at a flop input. Negative means the path is too slow for the clock.
- **Hold slack**: whether data arrives too early. It is independent of clock period.
- **Corners:** slow (slow transistors, low voltage, high temperature) is worst for setup; fast (fast transistors, high voltage, low temperature) is worst for hold; typical is nominal.
- Reported slack is the worst path (WNS) per corner, not per flop.

## Known issues / open items

- Buffer placement is unknown: the report gives only counts (24 baseline, 43 3-stage). Check `repair_timing` logs or `rebuffer*` / `split*` instances in the final netlist.
- Placed std-cell area is lower than synthesis area in both runs; cause not confirmed.
- Timing repair likely targets one corner (typically typical), which may explain the large slow-corner gap. Unverified.
- No simulation or gate-level simulation results are included.

## Next steps

1. Find the slow-corner critical path (`report_checks -path_delay max`) to locate the limiting stage.
2. Improve the slow corner: deeper pipeline, faster accumulate adder (e.g. carry-save), or relax the period to about 7.4 ns.
3. Run and report the 2-stage design.
4. Add functional and gate-level simulation against `Y <= Y + A*B` with the correct latency.

## Reproducing

Flow: OpenLane (run inside the `openlane-venv` environment) on sky130. Add your exact config and run commands here (e.g. config file name, `FP_CORE_UTIL` / `DIE_AREA`, `CLOCK_PERIOD = 4.0`).
