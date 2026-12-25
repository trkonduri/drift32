ZIG = python3 -m ziglang
all: game.bin obj_dir/Vcore
game.bin: game.c start.S link.ld
	$(ZIG) cc -target riscv32-freestanding -mcpu=generic_rv32 -O2 -nostdlib -Tlink.ld start.S game.c -o game.elf
	$(ZIG) objcopy -O binary game.elf game.bin
obj_dir/Vcore: core.sv sim.cpp
	verilator-cli --cc --exe --build -j 4 core.sv sim.cpp
play: all
	./obj_dir/Vcore
test: all
	python3 test.py
clean:
	rm -rf obj_dir game.elf game.bin timing.vcd
.PHONY: all play test clean

.PHONY: ppa45
ppa45: all
	bash run45.sh

.PHONY: dhrystone dhrystone45
dhrystone: obj_dir/Vcore
	python3 dhrystone.py

dhrystone45: ppa45 dhrystone
	cp build45/mapped.v build45/ng.lib sta45.tcl build45/dhry/
	cd build45/dhry && MHZ=400 sta -no_init -exit sta45.tcl >400.log 2>&1
	! grep -E '^Error|^Warning' build45/dhry/400.log
	grep -E '^worst slack|^Total ' build45/dhry/400.log

.PHONY: timing
timing:
	mkdir -p obj_dir/timing
	verilator-cli --binary --timing --assert --trace -j 4 --top-module timing_tb --Mdir obj_dir/timing core.sv timing_tb.sv
	./obj_dir/timing/Vtiming_tb
