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
	rm -rf obj_dir game.elf game.bin
.PHONY: all play test clean
