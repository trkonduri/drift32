# Drift32
A single-cycle RV32I CPU in SystemVerilog running **Drift Survey**, a bare-metal mine-clearing puzzle. The [Voyager demonstration](https://openai.com/index/voyager/) inspired the RTL-to-workload experiment. This educational core uses in-order execution and has no Linux or out-of-order machinery.

## Run on little-endian Linux
Install Python 3.12, venv, GNU Make and a C++ compiler. From this directory:

```sh
python3 -m venv .venv
. .venv/bin/activate
pip install ziglang==0.13.0 verilator==5.54.0
make test
make play
```

Type a lowercase letter a–y and press Enter to survey it. Uppercase toggles a marker (!). Numbers count hazards in the eight neighboring sectors. Zero automatically opens its neighbors. Reveal all 21 safe sectors to win. The layout is fixed for reproducibility. Try a first.

## Replay
```sh
./obj_dir/Vcore CJQXabdefghiklmnoprstuvwy
./obj_dir/Vcore ac
```

The winning run ends after 256,263 instructions before EBREAK:

```text
0 1 ! 2 1
0 1 1 2 !
1 1 1 1 1
1 ! 2 1 1
1 1 2 ! 1
SURVEY COMPLETE
```

## Machine
- core.sv has a synchronous active-high reset to PC zero, hardwired x0, combinational instruction and data reads and rising-edge writes with byte enables. Other registers have unspecified reset values.
- sim.cpp models shared 64 KiB zero-filled RAM behind the two ports. The image starts at zero, with stack descending from 0x10000. Word stores at 0x10000 emit characters. Word loads at 0x10004 consume a key. Only the firmware implements the game.
- FENCE needs no action on this blocking bus. Illegal instructions, misalignment, ECALL and EBREAK freeze the PC and suppress writes. The harness treats EBREAK as completion. No privileged mode, CSRs, interrupts or ISA extensions.
- test.py checks the rendered board against independent Python clue calculations and tests losses and flags. This is workload verification only. No formal ISA certification, timing closure or silicon performance claims.
