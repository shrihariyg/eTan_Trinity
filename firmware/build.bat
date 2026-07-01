@echo off
echo Compiling firmware...
riscv-none-elf-gcc -mabi=ilp32 -march=rv32im -Os -ffreestanding -nostdlib -T ../linker.ld ../start.S ../program/main.c -o firmware.elf
if %errorlevel% neq 0 (
    echo Error: Compilation failed. Make sure riscv-none-elf-gcc is installed and in your PATH.
    exit /b %errorlevel%
)

echo Generating binary...
riscv-none-elf-objcopy -O binary firmware.elf firmware.bin

echo Generating mem...
python -c "import sys; data = open(sys.argv[1], 'rb').read(); open(sys.argv[2], 'w').write('\n'.join(['%%08X' %% int.from_bytes(data[i:i+4], 'little') for i in range(0, len(data), 4)]))" firmware.bin firmware.mem

echo Done! firmware.mem generated.
