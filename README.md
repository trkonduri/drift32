# Drift32
A single-cycle RV32I CPU in SystemVerilog running **Drift32 Minefield**, a bare-metal mine-clearing puzzle. The [Voyager demonstration](https://openai.com/index/voyager/) inspired the RTL-to-workload experiment. This educational core uses in-order execution and has no Linux or out-of-order machinery.

[Play Drift32 Minefield](https://drift32-survey.velvetdisc256.chatgpt.site) · Private browser demo running the compiled firmware in a JavaScript RV32I emulator.

## Core schematic

![Drift32 single-cycle datapath](drift32-core.svg)

[Open the full-size schematic](drift32-core.svg)

## Instructions per cycle (IPC)

IPC = retired instructions / active clock cycles. The Verilator harness counts one retirement after each successful clock tick. Reset and the terminating EBREAK trap are excluded. Waiting for keyboard input advances no clock cycles.

| Firmware replay | Retired instructions | Active cycles | IPC |
| --- | ---: | ---: | ---: |
| Win with four flags | 256,199 | 256,199 | 1.00 |
| Reveal A then hit C | 64,299 | 64,299 | 1.00 |

The core finishes one instruction on each active cycle, including taken branches and loads. Separate instruction and data ports have zero wait states. The browser uses this same timing assumption. These counts do not measure clock frequency or browser speed.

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
- test.py checks the rendered board against independent Python clue calculations and tests losses and flags. This is workload verification only. No formal ISA certification, timing closure or silicon performance claims.
