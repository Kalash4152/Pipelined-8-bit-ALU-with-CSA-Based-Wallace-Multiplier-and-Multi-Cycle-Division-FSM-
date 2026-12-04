# Nine-operation ALU RTL-to-GDSII

The [ALU layout](final/gds/ALU.gds) closes at 100 MHz on sky130A HD. It implements the uppercase ALU core in ALU.v from revision 6cc4fd623f53d7f8ba832bb2907d3f4bf72dfae7 with the original handshake, flags and asynchronous reset.

| Build check | Result |
|---|---|
| Functional | The supplied RTL and routed-netlist benches passed 767 functional vectors and 226 ordered results, including reset during multiply and divide. [Functional gate log](evidence/eco10-tb_alu.log) and [ordered gate log](evidence/eco10-tb_alu_adjacent.log). |
| Timing | Worst setup +0.279364 ns and hold +0.108513 ns. Zero setup and hold TNS, slew, capacitance and fanout violations across nine extracted RC/PVT combinations. Timing includes reset recovery/removal, a 10 ns rising-edge clock and 2 ns external I/O delays. [Corner results](evidence/signoff-corners.csv) and [resolved constraints](evidence/resolved.json). |
| Physical | 189.380 by 200.100 micrometres, 2,048 standard cells including 215 sequential cells. Router, Magic and KLayout DRC counts, antenna violations, LVS errors and layout XOR differences all zero. [Acceptance log](evidence/acceptance.log). |
| GDS integrity | One top structure ALU, 63 structures, all references resolved. [SHA-256 and size](evidence/gds-inspection.log). |
| Lint | 446 generated cell-model timescale warnings, 17 width expansions, one truncation and two unused-bit warnings. The pinned RTL was synthesized directly. [Lint log](evidence/verilator-lint.log). |

## Timing closure and reproduction

The first route met setup and hold. One buffer exceeded its 0.75 ns transition limit in the slow corner, with seven affected pins. A global placement repair trial with a 0.30 ns implementation transition target consumed increasing host memory and was stopped. The released run uses the original implementation and signoff constraints. A local engineering change upgraded fanout150 from clkbuf_1 to clkbuf_2 in the first run's post-global-route repair checkpoint. OpenROAD legalized placement, rerouted and re-extracted the design. Both testbenches ran again on the final netlist. [ECO script](eco.tcl) and [command log](evidence/launch-eco10.log).

In the pinned LibreLane 3.0.17 Nix shell with the sky130A PDK described in the resolved settings, copy the pinned RTL, benches and ASIC_PORT inputs to Linux storage. Run the following commands from the project directory. The first command is expected to return a slew-check failure after it saves the checkpoint. Continue after confirming that specific diagnostic.

~~~bash
taskset -c 0,1 bash ASIC_PORT/build.sh target10
taskset -c 0,1 bash ASIC_PORT/close_slew.sh
taskset -c 0,1 bash ASIC_PORT/check_netlist.sh eco10
~~~

The delivered layout, LEF, timing views, parasitics and netlists are in final/. The complete run directories, exact RTL and simulator evidence are in [the run archive](evidence/wsl-runs.tar.gz). Gate simulation used functional library models. Timing comes from extracted STA. Core-level integration views are provided. Package power delivery and silicon operation are unverified.
