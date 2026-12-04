# Nine-operation pipelined 8-bit ALU — verification record

The FPGA release uses board top `alu_board` on the Arty A7-100T. The ASIC uses synthesis top `ALU` from RTL revision `6cc4fd6`. Board runs below were captured on 4 December 2026.

## RTL and board-wrapper simulation

767 functional vectors and 226 ordered results, including reset during multiply and divide. The board-wrapper bench separately exercises switch input, button bounce, LED readout and reset with shortened debounce counters. The following files contain the original bench outputs.

| Simulation | Output |
|---|---|
| alu | [Simulation transcript](simulation/alu.txt) |
| alu_adjacent | [Simulation transcript](simulation/alu_adjacent.txt) |
| board | [Simulation transcript](simulation/board.txt) |

### Replay the simulations

Run these commands from the repository root with Icarus Verilog and vvp on PATH. Each compile replaces the local simulation executable.

```sh
iverilog -g2012 -s tb_alu -o sim.vvp ALU.v ALU_TB.v
vvp sim.vvp
iverilog -g2012 -s tb_alu_adjacent -o sim.vvp ALU.v tb_alu_adjacent.v
vvp sim.vvp
iverilog -g2012 -s tb_board -o sim.vvp ALU.v alu_board.v verification/simulation/tb_board.v
vvp sim.vvp
```

## Earlier FPGA builds and USB UART tests

The initial and later standalone Vivado builds, combined probe builds, available programming logs, reports and bitstreams are preserved in the [FPGA run archive](history/fpga-run-records.zip). Look up each original path and its SHA-256 in the [inventory](history/inventory.csv). Identical files share a ZIP member. The archive also includes the historical combined-probe RTL, constraints and host checker with their original workspace paths.

The shared USB UART probe recorded two reset-separated sequences. For this core, **396 arithmetic and flag checks, plus two adjacent ADD/DIV0 checks** matched the expected values. The two workspace copies of the CSV are byte-identical and count as one acquisition. The CSV records commands, operands, expected values and actual responses. It contains datapath records through the final memory readback. Switch-and-button evidence comes from the ILA sessions below. [Full UART transcript](history/hardware-first.csv)

## Prompted ILA sessions

| Session | Saved CSV waveforms | Outcome |
|---|---:|---|
| [20261204_143008_548](diagnostics/20261204_143008_548) | 10 | Both passes issued FF, FF, opcode F. Intended arithmetic vectors failed. |
| [20261204_143230_573](diagnostics/20261204_143230_573) | 12 | Switch preflight reached 0000 and 1111. Both passes still issued opcode F with FF operands. |
| [20261204_143820_006](diagnostics/20261204_143820_006) | 6 | Stopped at ADD input 3. Switches matched 0000 but the entry field had already advanced to 3. |
| [20261204_143929_128](captures/20261204_143929_128) | 52 | Two resets and eight operations. Both runs passed input, result, flags, latency and LED bus checks. |
| [smoke](diagnostics/smoke) | 1 | ILA smoke capture succeeded. |

### Passing runs 1 and 2

Each run begins with BTN1 reset. Each waveform contains 1,024 samples. The corresponding CSV and native Vivado ILA files have matching stems. The saved build hashes identify the bitstream and debug probes used for the session. [Hardware grades](captures/20261204_143929_128/results.txt) · [Build hashes](captures/20261204_143929_128/local-build-hashes.csv)

Enter five nibbles per operation in order: A high, A low, B high, B low, opcode. Wait until the FPGA observes the requested switch setting and the script prompts for BTN0, then press once. Flags below use overflow, sign, carry, zero from high to low bit. Latency counts ILA samples from the accepted request to output valid.

| Operation | A / B / opcode (hex) | Result / flags (hex) | Latency | Run 1 / Run 2 |
|---|---|---|---:|---|
| ADD | FF / 01 / 0 | 0000 / 3 | 3 | [CSV](captures/20261204_143929_128/run1_step1.csv) / [CSV](captures/20261204_143929_128/run2_step1.csv) |
| MUL | FF / FF / 7 | FE01 / 4 | 4 | [CSV](captures/20261204_143929_128/run1_step2.csv) / [CSV](captures/20261204_143929_128/run2_step2.csv) |
| DIV | 07 / 03 / 8 | 0102 / 0 | 10 | [CSV](captures/20261204_143929_128/run1_step3.csv) / [CSV](captures/20261204_143929_128/run2_step3.csv) |
| DIV by zero | 32 / 00 / 8 | FFFF / C | 2 | [CSV](captures/20261204_143929_128/run1_step4.csv) / [CSV](captures/20261204_143929_128/run2_step4.csv) |

### Repeat the FPGA checks

From the repository root, replay the checker first. For a fresh capture, program the matching [bitstream and probe map](programming), then run the PowerShell command with Vivado 2024.1 and Python 3 available. Supply `-Vivado` with the full path to `vivado.bat` if needed. The script prints the new timestamped destination. The ILA records the digital signals inside the FPGA.

```powershell
python verification/check_alu_live.py verification/captures/20261204_143929_128
.\verification\run_alu_live.ps1
```

To rebuild the FPGA image, source `verification/prepare_vivado.tcl` in a neutral Vivado console opened at the repo root. Generate the bitstream after implementation. [Timing, utilization, power, routing and DRC reports](implementation)

## RTL-to-GDSII runs

| LibreLane run | Finding and disposition |
|---|---|
| [target10](../ASIC_PORT/evidence/target10-flow.log) | Setup and hold passed. One buffer exceeded the 0.75 ns transition limit across seven pins. |
| [slew10](../ASIC_PORT/evidence/slew10-flow.log) | Tighter placement transition target. Stopped as host memory use increased. |
| [eco10](../ASIC_PORT/evidence/eco10-flow.log) | Upsized fanout150, legalized, rerouted and re-extracted. Both gate benches passed. |

| Routed-netlist check | Transcript |
|---|---|
| eco10-tb_alu | [Gate simulation](../ASIC_PORT/evidence/eco10-tb_alu.log) |
| eco10-tb_alu_adjacent | [Gate simulation](../ASIC_PORT/evidence/eco10-tb_alu_adjacent.log) |
| target10-tb_alu | [Gate simulation](../ASIC_PORT/evidence/target10-tb_alu.log) |
| target10-tb_alu_adjacent | [Gate simulation](../ASIC_PORT/evidence/target10-tb_alu_adjacent.log) |

Functional gate simulation checks behavior with the cell models. Extracted static timing analysis checks the 10 ns constraint across nine RC/PVT combinations. [Per-corner setup, hold and electrical limits](../ASIC_PORT/evidence/signoff-corners.csv) · [DRC, LVS and STA reports](../ASIC_PORT/evidence/signoff) · [GDS structure and checksum](../ASIC_PORT/evidence/gds-inspection.log)

The [ASIC report](../ASIC_PORT/STATUS.md) gives the pinned environment and replay commands. The [full Linux run archive](../ASIC_PORT/evidence/wsl-runs.tar.gz) and [SHA-256](../ASIC_PORT/evidence/wsl-runs.tar.gz.sha256) preserve the build evidence.
