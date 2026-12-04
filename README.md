# Pipelined 8-bit ALU with Wallace Multiplier and Division FSM

## ASIC layout at 100 MHz

LibreLane 3.0.17 routed the `ALU` core using the sky130A high-density standard-cell library. [Final GDSII](ASIC_PORT/final/gds/ALU.gds) · [Build report](ASIC_PORT/STATUS.md)

![Final routed layout of the nine-operation ALU core, 189.380 by 200.100 micrometres](ASIC_PORT/final/render/ALU.png)

### Implementation and verification results

| Measurement | Result |
|---|---|
| Layout dimensions | 189.380 × 200.100 µm |
| Standard cells | 2,048 total, including 215 sequential cells |
| Clock closure | 100 MHz (10 ns) across 9 extracted corners |
| Worst setup slack | +0.279 ns |
| Worst hold slack | +0.109 ns |
| Total negative slack | 0 ns for setup and hold at every corner |
| Physical verification | 0 routing, Magic and KLayout DRC violations. 0 antenna violations. LVS matched. |
| Routed-netlist simulation | 767 functional vectors and 226 ordered results passed, including reset during multiply and divide |
| Arty A7-100T board test | All 8 operations across two runs passed result, flag and latency checks |

[Per-corner timing](ASIC_PORT/evidence/signoff-corners.csv) · [Physical signoff](ASIC_PORT/evidence/acceptance.log) · [Simulation logs](ASIC_PORT/evidence) · [Board results](verification/captures/20261204_143929_128/results.txt)

## Board verification revision

The local Arty image uses the corrected nine-op ALU. Issue an operation when vin and ready are both high and sample Y and flags on valid_out. MUL and DIV can stall issue. DIV returns {remainder, quotient}, or FFFF with overflow on a zero divisor. Unsupported opcodes also return FFFF with the error flag set, sign set, and carry and zero clear. Reset blocks acceptance and discards in-flight operations. The carry-save multiplier and restoring divider remain unsigned. The board wrapper accepts A and B as four nibbles followed by the opcode on BTN0. BTN1 resets. Switch pages 0, 1, 2 and 3 display result low, result high, status and entry position. ALU_TB.v checks values and flags. tb_alu_adjacent.v checks mixed-latency ordering and recovery after reset during multiply or divide. The historical description below documents the original revision.

## 📌 Overview

This project implements a **4-stage pipelined 8-bit ALU** in Verilog with mixed-latency execution units. The design integrates fast combinational operations, a **carry-save (CSA) based pipelined multiplier**, and a **multi-cycle restoring division FSM**, with proper result-valid synchronization and flag alignment.

---

## ⚙️ Key Features

* 4-stage pipeline (Input → Compute → Select → Output)
* Fast ALU operations (ADD, SUB, AND, OR, XOR, SHIFT)
* Pipelined multiplier using **carry-save reduction (Wallace-class)**
* Multi-cycle restoring division FSM
* Valid/ready signaling for mixed-latency operations
* Flag support: Zero (Z), Carry (C), Sign (S), Overflow (V)
* Fully synthesizable RTL (Vivado-compatible)

---

## 🏗️ Architecture

The design separates execution units and aligns outputs through a final selection stage:

* **Stage 1:** Input latch (A, B, opcode, vin)
* **Stage 2:** Fast ALU operations + intermediate flags
* **Parallel Units:**

  * Multiplier → pipelined CSA reduction
  * Divider → FSM-based iterative division
* **Stage 3:** Result selection (MUX based on opcode + valid signals)
* **Stage 4:** Output register + flag generation

---

## 🔢 Supported Operations

| Opcode | Operation                       |
| ------ | ------------------------------- |
| 0      | ADD                             |
| 1      | SUB                             |
| 2      | AND                             |
| 3      | OR                              |
| 4      | XOR                             |
| 5      | Shift Left                      |
| 6      | Shift Right                     |
| 7      | Multiply (Wallace/CSA pipeline) |
| 8      | Divide (FSM)                    |

---

## 🧠 Design Highlights

* Uses **carry-save accumulation** to avoid long carry propagation in multiplication
* Demonstrates **heterogeneous latency handling** within a unified pipeline
* Implements **valid signal propagation** to correctly align outputs
* Clean separation of datapath and control logic

---

## 📊 Performance Characteristics

* Fast operations: ~1–2 cycles latency
* Multiplication: ~3-cycle pipeline latency (1 result/cycle throughput)
* Division: ~8-cycle latency (FSM-based)

---

## 📷 Waveform / Simulation Output

<img width="1558" height="721" alt="image" src="https://github.com/user-attachments/assets/3ee93057-523b-4e0c-b004-d3446baa7ab4" />


---

## 🧪 Testbench

A simple clock-synchronous testbench is included to:

* Apply sequential operations using `vin`
* Observe latency differences between operations
* Validate flag correctness and output timing

---

## 🛠️ Tools Used

* Verilog HDL
* Xilinx Vivado (Simulation + Synthesis)
* XSim waveform viewer

---

## 🚀 Future Improvements

* Replace CSA multiplier with full FA/HA Wallace tree
* Add signed multiplication/division support
* Implement stall/ready handshake for division
* Add performance counters (latency tracking)

---

## 📎 Summary

This project demonstrates a **hardware-accurate ALU design** with realistic pipeline behavior, making it suitable for **VLSI, FPGA, and digital design portfolios**.


## Arty A7-100T verification, 4 December 2026

Both board runs passed addition, multiplication, division and division by zero, including flags, latency and the selected LED output. [Board captures](verification/captures/20261204_143929_128) · [Implementation reports](verification/implementation) · [RTL regressions](verification/simulation).

From the repository root, check the saved FPGA traces with Python 3:

```powershell
python verification/check_alu_live.py verification/captures/20261204_143929_128
```

To repeat the experiment, program the board with [the tested bitstream and matching debug probes](verification/programming). With Vivado 2024.1 on PATH, run:

```powershell
& .\verification\run_alu_live.ps1
```

Follow the switch and button prompts. The runner saves a new timestamped capture folder and grades both runs. Supply `-Vivado` with the full path to `vivado.bat` if needed. For a rebuilt image, supply `-ImageDirectory` with the folder containing the matching `.bit` and `.ltx` files. Earlier bring-up captures are under [diagnostics](verification/diagnostics).

To rebuild, source `verification/prepare_vivado.tcl` from a neutral Vivado Tcl console opened in the repository root, then select **Generate Bitstream**.
