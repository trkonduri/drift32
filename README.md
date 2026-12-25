# Drift32
A five-stage pipelined RV32I CPU in SystemVerilog running **Drift32 Minefield**, a bare-metal mine-clearing puzzle. The [Voyager demonstration](https://openai.com/index/voyager/) inspired the RTL-to-workload experiment. This educational core uses in-order execution and has no Linux or out-of-order machinery.

[Play Drift32 Minefield](https://drift32-survey.velvetdisc256.chatgpt.site) · Public browser demo running the compiled firmware in a JavaScript RV32I emulator.

## Core schematic

![Drift32 five-stage pipelined datapath](drift32-core.svg)

[Open the full-size schematic](drift32-core.svg)

## Pipeline timing and forwarding

[Full-size diagram](timing.svg) · [Verilator waveform](forwarding.vcd) · [Self-checking testbench](timing_tb.sv)

![Seven instructions through five pipeline stages with MEM and WB forwarding and a one-cycle load-use stall](timing.svg)

### Where forwarding happens

Each EX operand independently selects the newest matching nonzero destination. The input to `bypass()` is the source register number and its latched ID value. MEM wins over WB. If neither matches, EX uses the latched value. The two forwarded values feed ALU operations, branch comparisons, address generation and store data.

| Path | RTL in core.sv | Example in the trace |
| --- | --- | --- |
| EX/MEM → EX | [bypass, lines 31–36](https://github.com/trkonduri/drift32/blob/18308fd1a05a0ecdc95af24a17572f17970d3c27/core.sv#L31-L36) selects mresult when mv, mwrite and the destination match. | C5 supplies x2 = 7 to I3. C10 supplies x6 = 42 to the [store data path](https://github.com/trkonduri/drift32/blob/18308fd1a05a0ecdc95af24a17572f17970d3c27/core.sv#L133). |
| MEM/WB → EX | [bypass, lines 33–36](https://github.com/trkonduri/drift32/blob/18308fd1a05a0ecdc95af24a17572f17970d3c27/core.sv#L33-L36) selects wresult for a matching committed write. | C5 supplies x1 = 5 to I3. C9 supplies loaded x5 = 25 to I6. |
| MEM/WB → ID | [read_reg, lines 22–24](https://github.com/trkonduri/drift32/blob/18308fd1a05a0ecdc95af24a17572f17970d3c27/core.sv#L22-L24) bypasses a same-cycle register write before [ra and rb latch](https://github.com/trkonduri/drift32/blob/18308fd1a05a0ecdc95af24a17572f17970d3c27/core.sv#L143-L144). | I4 reads x1 = 5 in C5. I6 reads x4 = 17 in C8. |

**Why the bubble?** A load's data reaches [wresult at the end of MEM](https://github.com/trkonduri/drift32/blob/18308fd1a05a0ecdc95af24a17572f17970d3c27/core.sv#L129). In C7 the [interlock](https://github.com/trkonduri/drift32/blob/18308fd1a05a0ecdc95af24a17572f17970d3c27/core.sv#L103-L105) detects I6 needs x5. It [holds PC and IF/ID and clears ev](https://github.com/trkonduri/drift32/blob/18308fd1a05a0ecdc95af24a17572f17970d3c27/core.sv#L140-L145). C8 has no valid EX instruction. I6 executes in C9 using WB data.

Run `make timing` to print stage occupancy and generate `timing.vcd`. In GTKWave inspect `dut.a`, `dut.b`, `dut.ra`, `dut.rb`, `dut.mresult`, `dut.wresult`, `dut.stall`, `dut.ev` and `dut.wd`. The testbench clock illustrates cycle order only. The delay is unrelated to the 45 nm timing estimate.

## Pipeline behavior

| Stage | Operation |
| --- | --- |
| IF | Fetch at pc and predict pc + 4. |
| ID | Read registers with a WB bypass. Detect true dependencies on a load in EX. |
| EX | Forward from MEM before WB, execute the ALU, compute addresses and resolve control flow. |
| MEM | Apply store byte enables or align and extend load data. |
| WB | Count valid non-faulting instructions, including stores and branches. Write enabled register results except x0. |

Each pipeline boundary has a valid bit. A load-use dependency holds PC and IF/ID and injects one bubble into EX. A nonsequential branch or jump flushes two younger slots. Faults squash younger work while older instructions drain. The simulator reads data only when mem_read is asserted, so speculative fetches never consume input.

## Instructions per cycle (IPC)

Verilator counts retire pulses and active rising edges. Reset, host input delays and the final EBREAK retirement are excluded. With zero wait states, replay cycles equal retired instructions + 4 initial cycles + load-use stalls + 2 × redirects.

| Replay | Retired | Stalls | Redirects | Cycles | IPC |
| --- | ---: | ---: | ---: | ---: | ---: |
| Win with four flags | 256,199 | 2,025 | 31,526 | 321,280 | 0.797 |
| Reveal A then hit C | 64,299 | 237 | 7,709 | 79,958 | 0.804 |

The browser emulator models this timing for the executed prefix through WB. Both final counts match RTL. The previous single-cycle model achieved 1.00 IPC. No clock-frequency or wall-time speedup has been established.

## Dhrystone 2.1 on the five-stage core

**0.711773 IPC and 13.151 mW estimated at 400 MHz.** The 1,000-iteration run passed final checks on records, arrays, globals, strings and local values. [Raw report](dhrystone45-report.txt)

| Workload | Retired | Cycles | IPC | Estimated power at 400 MHz |
| --- | ---: | ---: | ---: | ---: |
| Dhrystone 2.1 loop | 790,571 | 1,110,707 | 0.711773 | 13.151 mW |
| Minefield win | 256,199 | 321,280 | 0.797432 | 13.215 mW |

Dhrystone incurred 56,000 load-use stalls and 132,068 redirects. The benchmark loop took 2.777 ms of modeled execution at 400 MHz. Power includes 10.926 mW internal, 1.877 mW net switching and 0.348 mW leakage. Both rows use the same mapped netlist and separate activity profiles.

Run `make dhrystone` for RTL simulation or `make dhrystone45` for simulation plus synthesis and OpenSTA. The [benchmark driver](dhrystone.py) fetches hash-checked [SiFive sources](https://github.com/sifive/benchmark-dhrystone/tree/0ddff533cc9052c524990d5ace4560372053314b). The bare-metal port uses static records, simple C string routines and no OS timers. It compiles separate translation units with Zig 0.13.0 cc, RV32I, -O2, -fno-builtin, GNU89 and no LTO. Legacy procedures have implicit int return types and unused return values, which produce compiler warnings.

Verilator counts active cycles and retirements strictly between two marker instructions at writeback. Initialization, marker retirements and final checks are excluded. Input activity is sampled over that same window for OpenSTA. This is a workload characterization without a standardized SPEC or DMIPS score.

## Nangate 45 nm estimates

[Timing and power report](nangate45-report.txt) · Core only, including the flip-flop register file. Typical library corner at 1.10 V and 25 °C. This is a mapped netlist estimate before placement and routing.

| Metric | Result |
| --- | ---: |
| Standard cells | 9,673 including 1,516 DFFs |
| Total cell area | 17,152.21 µm² (0.01715 mm²) |
| Sequential cell area | 6,855.35 µm² |
| NAND2_X1 equivalents | 21,494 at 0.798 µm² each |
| Evaluation clock | 400 MHz (2.5 ns) |
| Worst setup / hold slack at 400 MHz | +0.29183 / +0.09731 ns |
| Estimated setup limit | 452.86 MHz (2.20817 ns) |
| Internal / net switching power at 400 MHz | 10.975 / 1.892 mW |
| Leakage at 400 MHz | 0.348 mW |
| Total power at 400 MHz | 13.215 mW |
| Estimated energy for winning replay | 10.61 µJ over 803.2 µs of active execution |

The worst setup path starts at synchronous reset and ends at a flip-flop. Setup slack is +4.22 ps at 452 MHz and −0.67 ps at 453 MHz. The clock limit includes 100 ps setup uncertainty. I/O delays are 200 ps, input and clock transitions 50 ps, and output loads 5 fF. Hold is checked with an ideal clock and zero hold uncertainty. External RAM timing is outside the analysis.

The simulator samples each instruction and data input bit once per active cycle over the 321,280-cycle winning replay. OpenSTA propagates the measured toggle rates and high-state probabilities through the mapped logic with reset inactive. Power is an average estimate for this workload. Internal gate transitions and glitches were not directly simulated. Cell area excludes layout whitespace. Estimates exclude RAM, peripherals, clock-tree implementation, routed parasitics and PVT variation. Actual silicon frequency and power may differ.

### Reproduce the estimates

After the normal build below, install Yosys 0.52 with its matching ABC, OpenSTA 2.0.17 (sta), curl and sha256sum. Run `make ppa45`. The flow downloads the [Nangate typical Liberty file](https://github.com/The-OpenROAD-Project/OpenROAD-flow-scripts/tree/master/flow/platforms/nangate45/lib), checks its SHA-256, maps and sizes cells with ABC, and runs three timing and power checks. The 453 MHz setup violation is intentional. See `build45/synth.log`, `build45/400.log`, `build45/452.log`, `build45/453.log` and `build45/activity.tcl`. Tool versions and firmware changes can affect the results.

## Run on little-endian Linux
Install Python 3.12, venv, GNU Make and a C++ compiler. From this directory:

```sh
python3 -m venv .venv
. .venv/bin/activate
pip install ziglang==0.13.0 verilator==5.54.0
make test
make play
```

Type a lowercase letter a–y and press Enter to reveal it. Uppercase toggles a marker (!). Numbers count hazards in the eight neighboring sectors. Zero automatically opens its neighbors. Reveal all 21 safe sectors to win. The layout is fixed for reproducibility. Try a first.

## Replay
```sh
./obj_dir/Vcore CJQXabdefghiklmnoprstuvwy
./obj_dir/Vcore ac
```

The winning run ends after 256,199 instructions before EBREAK:

```text
0 1 ! 2 1
0 1 1 2 !
1 1 1 1 1
1 ! 2 1 1
1 1 2 ! 1
MINEFIELD CLEAR
```

## Machine
- core.sv has a synchronous active-high reset to PC zero, hardwired x0, combinational instruction and data reads and rising-edge writes with byte enables. Other registers have unspecified reset values.
- sim.cpp models shared 64 KiB zero-filled RAM behind the two ports. The image starts at zero, with stack descending from 0x10000. Word stores at 0x10000 emit characters. Word loads at 0x10004 consume a key. Only the firmware implements the game.
- FENCE needs no action on this blocking bus. Illegal instructions, misalignment, ECALL and EBREAK freeze the PC and suppress writes. The harness treats EBREAK as completion. No privileged mode, CSRs, interrupts or ISA extensions.
- test.py tests forwarding, stalls, redirects and traps. It also checks the rendered board against independent Python clue calculations and tests losses and flags. This is workload verification only. No formal ISA certification, timing closure or silicon performance claims.
