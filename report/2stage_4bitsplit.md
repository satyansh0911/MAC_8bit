cat > results/case4_pp3/README.md << 'EOF'
# Case 4: 2-stage 8-bit MAC with a 4-bit split (pp3)

RTL to GDSII on SkyWater SKY130 with Yosys and OpenLane. This is the first design that uses only two pipeline stages but still meets the 4 ns clock.

## What this design is

Each 8-bit input is split into a high and a low 4-bit half, so that

`A x B = ll + 16 x (lh + hl) + 256 x hh`

- **Stage 1:** four small 4x4 multiplications run in parallel. `ll` fills bits 7:0 and `hh` fills bits 15:8, so they do not overlap and are stored together as one 16-bit word (no adder). `lh + hl` is added once and stored as a 9-bit word. The enable is stored in one flip-flop.
- **Stage 2:** `Y <= Y + {hh,ll} + (mid << 4)` when the stored enable is 1.
- Reset is synchronous and active high. It clears `Y` and the stored enable, so it also flushes data in flight.
- **Latency 2** clock edges, **throughput 1 result per clock**, **46 flip-flops** (16 + 9 + 1 + 20).

## Files

| File | Purpose |
|---|---|
| `rtl/case4_pp3/mac8.v` | RTL |
| `tb/case4_pp3/mac8_tb.v` | Self-checking testbench (latency 2, checks every clock and the final sum) |
| `configs/case4_pp3.json` | OpenLane configuration |
| `constraints/constraints.sdc` | 4 ns clock, 0.15 ns uncertainty, 0.8 ns input and output delay |
| `results/case4_pp3/` | Reports, `summary.json`, `summary.md`, `mac8.gds` |

## Reproduce

```bash
source ~/openlane-venv/bin/activate
iverilog -g2005 -o /tmp/sim_c4 rtl/case4_pp3/mac8.v tb/case4_pp3/mac8_tb.v && vvp /tmp/sim_c4
python -m openlane --dockerized --run-tag case4_pp3 --skip Checker.SetupViolations configs/case4_pp3.json
python scripts/extract_case.py case4_pp3
```

Layout settings (the same for all five cases): utilization 75, placement density 85, synthesis strategy AREA 0, left/right margin multiple 12, top/bottom margin multiple 2, clock 4 ns. The option `--skip Checker.SetupViolations` lets the flow finish even if a corner fails timing, so every run can be read and compared.

## Results (after layout, typical corner unless stated)

| Item | Value |
|---|---|
| Clock period | 4.0 ns |
| Cells after synthesis (total / combinational / flip-flops) | 517 / 471 / 46 |
| Cell area after synthesis | 5,370.15 um2 (flip-flops 978.44 um2) |
| Placed instances after layout (flip-flops) | 713 (46) |
| Standard-cell / core / die area | 5,561.6 / 7,098.1 / 9,134.6 um2 |
| Utilization | 78.4 % |
| Setup slack typical / slow / fast | +0.342 / -2.325 / +1.393 ns |
| Setup slack register-to-register (typical) | +0.687 ns |
| Hold slack typical / slow / fast | +0.328 / +0.577 / +0.151 ns |
| Critical delay / maximum frequency (typical) | 3.658 ns / 273 MHz |
| Power, typical: total (internal + switching) | 2.422 mW (1.529 + 0.893) |
| Power split | Sequential 0.621 mW, Combinational 1.392 mW, Clock 0.409 mW |
| Setup / hold buffers added | 50 / 0 |
| Wirelength | 10,720 um |
| DRC Magic / KLayout / routing DRC | 0 / 0 / 0 |
| LVS errors / antenna nets | 0 / 0 |

Maximum frequency is calculated as 1 / (4 ns - typical setup slack).

![Floorplan](images/floorplan.png)
![Placement](images/placement.png)
![Clock tree](images/clock_tree.png)
![Routing](images/routing.png)
![Final layout](images/final_layout.png)

## Targets: met and not met

| Target | Result | Status |
|---|---|---|
| Clock period <= 4 ns | 3.658 ns | Met |
| Frequency >= 250 MHz | 273 MHz | Met |
| Area <= 10,000 um2 | cells 5,562, core 7,098, die 9,135 | Met |
| Power <= 2 mW | 2.422 mW (21 % over) | **Not met** |
| Setup slack >= 0 | +0.342 typical, +1.393 fast, -2.325 slow | Met at typical and fast, **not met at slow** |
| Hold slack >= 0 | +0.328 / +0.577 / +0.151 ns | Met at all corners |
| DRC = 0 | 0 / 0 / 0 | Met |
| LVS pass | 0 errors | Met |

## Analysis

**Timing.** The design meets 4 ns at the typical corner with 0.342 ns to spare. The worst register-to-register slack (+0.687 ns) is larger than the overall worst slack (+0.342 ns), so the limiting path starts at an input port. Its delay includes the 0.8 ns input delay from the constraint file, plus a 4x4 multiplier and the 9-bit add. The exact path is in `results/case4_pp3/timing_typical_max.rpt`. At the slow corner (100 C, 1.60 V) the same logic is much slower and setup fails by 2.325 ns, so it would need about 6.3 ns (about 158 MHz) there. Closing that corner would need more registers, which costs power. Hold is positive at all corners, and no hold buffers were needed.

**Area.** Cell area is 5,562 um2 after layout, about 3.6 % above the 5,370 um2 after synthesis, because layout adds clock-tree cells and repair buffers. The die (9,135 um2) is inside the 10,000 um2 limit. The 46 flip-flops are 8.9 % of the cells after synthesis (46 of 517) but 18.2 % of the cell area, because one flip-flop is much larger than an average gate.

**Power.** Total power is 2.422 mW, which misses the 2 mW target by about 21 %. About 57 % comes from the combinational logic (the multipliers and adders), 26 % from the flip-flops and 17 % from the clock. Internal power is 63 % of the total and switching power 37 %. Leakage is negligible. Power is an OpenSTA estimate with default switching activity, so it is good for comparing cases and not an exact silicon number.

**Physical checks.** DRC, LVS and antenna checks are all clean.

## Comparison with the other cases (identical settings)

| Case | Flip-flops | Std-cell area (um2) | Die (um2) | Setup typical (ns) | Setup slow (ns) | Power (mW) | Max frequency (MHz) |
|---|---|---|---|---|---|---|---|
| 1 Baseline | 20 | 4,129 | 7,902 | -1.092 | -4.943 | 2.719 | 196 |
| 2 3-stage | 54 | 5,403 | 9,329 | +0.123 | -3.375 | 3.097 | 258 |
| 3 4-stage | 79 | 6,696 | 10,434 | +0.499 | -2.772 | 3.667 | 286 |
| **4 pp3 (this)** | **46** | **5,562** | **9,135** | **+0.342** | **-2.325** | **2.422** | **273** |

Compared with Case 1, this design is 39 % faster, 35 % larger in cell area and 11 % lower in power. Compared with Case 2 it is 6 % faster, 3 % larger and 22 % lower in power. Compared with Case 3 it is 4 % slower, 17 % smaller and 34 % lower in power, and it fits inside the die limit that Case 3 exceeds. I have not isolated why power drops when the stages are added in this way, so this is an observation and not a proven cause.

## Limitations

- Timing is judged at the typical corner. The slow corner fails.
- Each configuration was run once, so differences of a few percent between runs should not be over-read.
- Input and output delays (0.8 ns) and clock uncertainty (0.15 ns) are assumptions made for this project.

## Next

Case 5 removes the extra enable flip-flop and the 20 enable selectors, and it brings power under 2 mW.
EOF
