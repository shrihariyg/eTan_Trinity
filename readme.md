# picouC — eTan Trinity  
### RISC-V Soft-Core Microcontroller on FPGA (Basys3)

[![RISC-V](https://img.shields.io/badge/ISA-RISC--V%20RV32IM-blue)](https://riscv.org/)
[![FPGA](https://img.shields.io/badge/Target-Xilinx%20Basys3-orange)](https://digilent.com/basys3)
[![Toolchain](https://img.shields.io/badge/Toolchain-xpack--riscv--none--elf--gcc-green)](https://github.com/xpack-dev-tools/riscv-none-elf-gcc-xpack)
[![Vivado](https://img.shields.io/badge/EDA-Vivado%202024-red)](https://www.xilinx.com/support/download.html)

---

## What is this?

**eTan Trinity** is an open-source, FPGA-based 8-pin microcontroller — a soft-core SoC that faithfully reproduces the digital peripherals of an ATtiny204-class device using a **PicoRV32 RISC-V CPU** at its core.

It is fully programmable in C, targets the **Digilent Basys3** FPGA board, and exposes all 6 I/O pins via a **Pmod JC** connector so you can connect real-world sensors, LEDs, and other peripherals exactly as you would with a physical microcontroller.

---

## Feature Overview

| Feature | Detail |
|---|---|
| **CPU** | PicoRV32 (RV32IM) @ 100 MHz |
| **Flash (BRAM)** | 4 KB, loaded from `firmware.mem` |
| **GPIO** | 6 bidirectional pins (PA0–PA3, PA6, PA7) |
| **UART/USART** | Full-duplex, 9600 baud, wired to Basys3 USB-UART bridge |
| **SPI Master** | 8-bit, mode 0, configurable via PORTMUX |
| **TWI/I2C Master** | START/STOP/byte-write, open-drain |
| **Timer** | 32-bit free-running counter @ 100 MHz |
| **Watchdog** | ~1 s timeout, resets CPU if not petted |
| **PORTMUX** | Firmware-selectable peripheral-to-pin routing |
| **Boot LED** | LD0 lights on successful CPU boot |
| **Debug GPIO** | SW0 / SW1 slide switches readable by firmware |

---

## Pin Mapping (eTan Trinity ↔ Basys3)

### Pmod JC (ATtiny204 PA port)

```
Pmod JC Header
  ┌────────────────────────────────────┐
  │ JC1(PA0)  JC2(PA1)  JC3(PA2)  JC4(PA3) │   ← Top row
  │ GND       GND       GND       GND       │
  │ VCC       VCC       VCC       VCC       │
  │ JC7(PA6)  JC8(PA7)  JC9(nc)   JC10(nc) │   ← Bottom row
  └────────────────────────────────────┘
```

| Pmod Pin | ATtiny Pin | Default Function | Alt Function (PORTMUX) |
|---|---|---|---|
| JC1 | PA0 | SPI_CS | GPIO |
| JC2 | PA1 | SPI_MOSI | UART_TX (alt) / GPIO |
| JC3 | PA2 | SPI_MISO / TWI_SDA | UART_RX (alt) / GPIO |
| JC4 | PA3 | SPI_SCK / TWI_SCL | GPIO |
| JC7 | PA6 | **UART_TX** | SPI_MOSI (alt) / GPIO |
| JC8 | PA7 | **UART_RX** | SPI_MISO (alt) / GPIO |

### Onboard Resources

| Basys3 Resource | picouC Function |
|---|---|
| LD0 | Boot OK LED (lights after successful boot) |
| SW0 | GPIO input → `GPIO_SW[0]` |
| SW1 | GPIO input → `GPIO_SW[1]` |
| BTNC | System Reset (active HIGH) |
| USB-UART Bridge | Parallel UART connection (TX only mirrored) |

---

## Memory Map

```
0x00000000 – 0x00000FFF   BRAM (4 KB firmware)
0x10000000                PORTA.OUT  / PORTA.IN (read)
0x10000004                PORTA.DIR  (1=output, 0=input)
0x10000008                PORTA.IN   (physical pin state)
0x10000010                PORTMUX.CTRLB
0x10000020                HW Timer   (32-bit, read-only)
0x10000030                Watchdog   (write any to pet)
0x10000040                USART      (write=TX, read[16]=rx_valid,[8]=tx_ready,[7:0]=rx_data)
0x10000050                SPI        (write=MOSI, read[8]=ready,[7:0]=MISO)
0x10000060                TWI Data   (write byte)
0x10000064                TWI START  (write 1)
0x10000068                TWI STOP   (write 1)
0x10000070                LED_BOOT   (write 1 to light LD0)
0x10000074                GPIO_SW    (read SW1,SW0)
```

---

## Project Structure

```
picouC_ATtiny204/
├── src/
│   ├── rtl/
│   │   ├── top.v           ← Top-level SoC (PORT, PORTMUX, memory map)
│   │   ├── uart.v          ← Full-duplex USART
│   │   ├── spi_master.v    ← SPI master
│   │   └── i2c_master.v    ← TWI/I2C master
│   ├── tb/
│   │   └── tb_top.v        ← SystemVerilog testbench
│   └── xdc/
│       └── basys3.xdc      ← Xilinx pin constraints
├── program/
│   └── main.c              ← Demo firmware (C)
├── firmware/
│   ├── build.bat           ← Compile firmware (Windows)
│   └── firmware.mem        ← Compiled firmware image
├── doc/
│   ├── README.md           ← Detailed doc folder README
│   ├── user_manual.md      ← Detailed user manual
│   └── trinity_datasheet.md← eTan Trinity datasheet
├── readme.md               ← Root README (this file)
├── usermanual.md           ← Root User Manual
├── datasheet.txt           ← Root Datasheet (text format)
├── requirements.txt        ← Python requirements
├── linker.ld               ← RISC-V linker script
├── start.S                 ← Assembly startup (stack init)
├── Makefile                ← Build system (Linux/WSL)
└── create_project.tcl      ← Vivado project generator
```

---

## Quick Start

1. **Compile firmware** — run `firmware\build.bat` (Windows) or `make` (Linux/WSL)
2. **Generate Vivado project** — in Vivado Tcl Console:
   ```tcl
   cd G:/Python/picouC_ATtiny204
   source create_project.tcl
   ```
3. **Add `firmware.mem`** — ensure `firmware/firmware.mem` is in the simulation working directory.
4. **Simulate** — set `tb_top.v` as the top, compile as SystemVerilog, run.
5. **Implement** — Run Synthesis → Implementation → Generate Bitstream.
6. **Program** — Flash the `.bit` file to the Basys3 via Vivado Hardware Manager.

See [usermanual.md](usermanual.md) for detailed instructions.

---

## License
Open-source project. PicoRV32 CPU core is copyright Clifford Wolf, licensed under ISC.
