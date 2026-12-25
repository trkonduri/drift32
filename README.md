# Drift32
A five-stage pipelined RV32I CPU in SystemVerilog running **Drift32 Minefield**, a bare-metal mine-clearing puzzle. The [Voyager demonstration](https://openai.com/index/voyager/) inspired the RTL-to-workload experiment. This educational core uses in-order execution and has no Linux or out-of-order machinery.

[Play Drift32 Minefield](https://drift32-survey.velvetdisc256.chatgpt.site) · Private browser demo running the compiled firmware in a JavaScript RV32I emulator.

## Core schematic

![Drift32 five-stage pipelined datapath](drift32-core.svg)

[Open the full-size schematic](drift32-core.svg)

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
