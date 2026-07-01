# Walkthrough: ATtiny204 Replicated on PicoRV32

I have completed the setup for the new `picouC_ATtiny204` project! We have successfully created a custom System-on-Chip (SoC) that replicates the core functionality of an ATtiny204.

## What was implemented?

All the files have been created in `g:\Python\picouC_ATtiny204\`.

1. **Custom Hardware Peripherals (Verilog)**
   - **`spi_master.v`**: A hardware SPI state machine for sending bytes over MOSI/MISO.
   - **`i2c_master.v`**: A basic hardware I2C state machine supporting START/STOP conditions and byte transmission.
   - **`uart.v`**: A simple UART transmitter.
   - **`top.v`**: We wired all these peripherals to the PicoRV32 memory bus. We also implemented a **Hardware Timer**, a **Watchdog Timer (WDT)**, and **PWM** natively inside the top module. 

2. **Constraints (`basys3.xdc`)**
   - We mapped the new SPI and I2C interfaces to the Basys 3 PMOD headers.
   - We retained mappings for the 16 Switches, 16 LEDs, the 100MHz clock, and UART.

3. **C Firmware Build System**
   - **`main.c`**: We wrote a simple C program that tests the new peripherals (PWM, GPIO, UART, Timer, Watchdog, and SPI).
   - **`linker.ld` & `start.S`**: Custom linker script and assembly startup code to place the program correctly in the 4KB block RAM and initialize the stack pointer.
   - **`Makefile`**: Configured to use your `xpack-riscv-none-elf-gcc` toolchain. Running `make` will compile the C code directly into `firmware.hex`.

4. **Vivado Automation Scripts**
   - **`create_project.tcl`**: Run this to instantly generate the Vivado project file (`picouC_ATtiny204.xpr`) with all sources and constraints attached.
   - **`build.tcl`**: Run this to automate Synthesis, Implementation, and Bitstream generation.

---

> [!TIP]
> **How to Build & Run Everything:**
> 1. Open your terminal in `g:\Python\picouC_ATtiny204\`.
> 2. Run `make` to compile `main.c` into `firmware.hex`.
> 3. Run `vivado -mode batch -source create_project.tcl` to generate the project.
> 4. You can then open the project in the Vivado GUI, or run `vivado -mode batch -source build.tcl` to compile the bitstream!
