# Nine-operation pipelined 8-bit ALU

RTL and testbench by me; Vivado/LibreLane automation scripted with AI assistance.

The core accepts two 8-bit operands and an 8-bit opcode on `vin && ready`. Opcodes 0–8 select ADD, SUB, AND, OR, XOR, SHL, SHR, unsigned MUL and unsigned DIV. The Wallace-tree multiplier and restoring divider share the result interface with the fast operations. Sample the 16-bit result and flags on `valid_out`. Division packs remainder above quotient. Divide-by-zero and unsupported opcodes return 0xFFFF with the error flag set. Reset is active-high and asynchronous. [Core RTL](ALU.v) · [FPGA wrapper](alu_board.v)

## ASIC layout at 100 MHz

LibreLane 3.0.17 implemented `ALU` in sky130A with the high-density standard-cell library. The final layout closes at 10 ns across nine extracted timing corners. [Final GDSII](ASIC_PORT/final/gds/ALU.gds) · [ASIC build report](ASIC_PORT/STATUS.md)

![Final routed layout of Nine-operation pipelined 8-bit ALU](ASIC_PORT/final/render/ALU.png)

| Measurement or test | Released result |
|---|---|
| Layout dimensions | 189.380 × 200.100 µm |
| ASIC area and standard cells | 37,894.9 µm² and 2,048 standard cells |
| ASIC worst setup / hold slack | +0.279 ns / +0.109 ns. Zero setup and hold TNS at every corner. |
| Physical signoff | Zero router, Magic and KLayout DRC violations, zero antenna violations, matching LVS and zero stream-out XOR differences |
| RTL and routed-netlist verification | 767 functional vectors and 226 ordered results, including reset during multiply and divide |
| Arty A7-100T implementation | Vivado 2024.1 at 100 MHz. Worst setup / hold slack +4.162 ns / +0.046 ns. |
| USB UART board probe | 396 arithmetic and flag checks, plus two adjacent ADD/DIV0 checks passed across two sequences |
| Switch-and-button board test | Two resets and eight operations. Both runs passed input, result, flags, latency and LED bus checks. |

[Complete run history and reproduction commands](verification/RUNS.md) · [FPGA implementation reports](verification/implementation) · [Physical signoff](ASIC_PORT/evidence/acceptance.log) · [Timing by corner](ASIC_PORT/evidence/signoff-corners.csv)

## Use the release

- **Check the board results offline.** Run `python verification/check_alu_live.py verification/captures/20261204_143929_128` from the repository root. [Raw ILA captures and grades](verification/captures/20261204_143929_128)
- **Repeat the board test.** Program the Arty A7-100T with the matching bitstream and probes, then run `.\verification\run_alu_live.ps1` in Windows PowerShell. Follow each switch and button prompt. [Programming files](verification/programming)
- **Integrate the ASIC core.** Use the LEF, netlist, timing libraries, extracted parasitics and GDSII from the final export. The physical results cover the core. Chip-level pads, package power delivery and silicon operation remain unverified. [Integration views](ASIC_PORT/final) · [Resolved configuration](ASIC_PORT/evidence/resolved.json)
