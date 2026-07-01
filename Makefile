CC=riscv-none-elf-gcc
OBJCOPY=riscv-none-elf-objcopy

CFLAGS=-mabi=ilp32 -march=rv32im -Os -ffreestanding -nostdlib -T linker.ld

all: firmware/firmware.mem

firmware/firmware.elf: start.S program/main.c
	$(CC) $(CFLAGS) $^ -o $@

firmware/firmware.bin: firmware/firmware.elf
	$(OBJCOPY) -O binary $< $@

firmware/firmware.mem: firmware/firmware.bin
	python -c "import sys; data = sys.stdin.buffer.read(); print('\n'.join(['%08X' % int.from_bytes(data[i:i+4], 'little') for i in range(0, len(data), 4)]))" < $< > $@

clean:
	rm -f firmware/firmware.elf firmware/firmware.bin firmware/firmware.mem
