# picouC — eTan Trinity  
## User Manual  
**Revision 1.0 — May 2026**

---

## Table of Contents
1. [Introduction](#1-introduction)
2. [Hardware Requirements](#2-hardware-requirements)
3. [Software Requirements](#3-software-requirements)
4. [Project Setup](#4-project-setup)
5. [Building the Firmware](#5-building-the-firmware)
6. [Creating the Vivado Project](#6-creating-the-vivado-project)
7. [Running Simulation](#7-running-simulation)
8. [Implementing on Hardware](#8-implementing-on-hardware)
9. [Using the Board](#9-using-the-board)
10. [Writing Your Own Firmware](#10-writing-your-own-firmware)
11. [PORTMUX Configuration](#11-portmux-configuration)
12. [Peripheral Reference](#12-peripheral-reference)
13. [Troubleshooting](#13-troubleshooting)

---

## 1. Introduction

The **picouC eTan Trinity** is a RISC-V soft-core microcontroller implemented on a Xilinx Artix-7 FPGA (Digilent Basys3 board). It emulates the peripheral architecture of an 8-pin ATtiny204-class microcontroller using the PicoRV32 open-source RISC-V CPU core.

The Trinity exposes 6 bidirectional I/O pins through the Basys3 **Pmod JC** connector, allowing you to connect real sensors, LEDs, servos, and other hardware just as you would with a physical microcontroller.

Firmware is written in **C**, compiled with the **RISC-V GNU toolchain**, and loaded into Block RAM as a `.mem` file.

---

## 2. Hardware Requirements

| Item | Details |
|---|---|
| **FPGA Board** | Digilent Basys3 (Artix-7 XC7A35T) |
| **USB Cable** | Micro-USB (programming + UART) |
| **Pmod Accessories** | Sensors / LEDs connected to Pmod JC |
| **Jumper Wire** (optional) | To bridge USB-UART RX ↔ PA7 for full PC terminal |

### Pmod JC Header Pinout

Connect your peripherals to Pmod JC (right side of board, middle connector):

```
   ┌──────────────────────────────────────────┐
   │  PA0    PA1    PA2    PA3   (top row)     │
   │  GND    GND    GND    GND                │
   │  VCC    VCC    VCC    VCC                │
   │  PA6    PA7    (nc)   (nc)  (bottom row) │
   └──────────────────────────────────────────┘
```

> [!NOTE]
> PA2 and PA3 have internal pull-ups enabled (for TWI/I2C). PA0 through PA7 are **3.3V** logic. Do **not** connect 5V devices directly.

---

## 3. Software Requirements

| Tool | Purpose | Download |
|---|---|---|
| **Vivado 2024.x** (WebPack, free) | Synthesis, simulation, bitstream | [Xilinx](https://www.xilinx.com/support/download.html) |
| **xpack-riscv-none-elf-gcc 15.x** | Compile C firmware | [xpack-dev-tools](https://github.com/xpack-dev-tools/riscv-none-elf-gcc-xpack/releases) |
| **Python 3** | Binary → `.mem` conversion | [python.org](https://www.python.org/) |
| **PuTTY / Tera Term** | UART terminal | Any serial terminal |

> [!IMPORTANT]
> Add the RISC-V toolchain to your `PATH`. E.g.:  
> `C:\xpack-riscv-none-elf-gcc-15.2.0-1\bin`

---

## 4. Project Setup

Clone or copy the project to a local directory (no spaces in the path):

```
G:\Python\picouC_ATtiny204\
```

Verify the directory structure matches the one shown in [readme.md](readme.md).

---

## 5. Building the Firmware

### Windows (Recommended)

```powershell
cd G:\Python\picouC_ATtiny204\firmware
.\build.bat
```

This produces:
- `firmware.elf` — ELF binary
- `firmware.bin` — Raw binary
- `firmware.mem` — Hex memory image for Vivado simulation and synthesis

### Linux / WSL

```bash
cd /mnt/g/Python/picouC_ATtiny204
make
```

> [!TIP]
> After building, copy `firmware.mem` to the Vivado simulation working directory:  
> `picouC_ATtiny204/picouC_ATtiny204.sim/sim_1/behav/xsim/`

---

## 6. Creating the Vivado Project

1. Open **Vivado 2024.x**
2. In the **Tcl Console** at the bottom, run:

```tcl
cd G:/Python/picouC_ATtiny204
source create_project.tcl
```

3. Vivado will create `picouC_ATtiny204/picouC_ATtiny204.xpr` with all sources and constraints already added.

> [!IMPORTANT]
> After the project is created, right-click `tb_top.v` in the Sources panel → **Properties** → set **File Type** to **SystemVerilog**. This is required for `automatic` tasks, `join_any`, and `disable fork`.

---

## 7. Running Simulation

1. In Vivado, expand **Simulation Sources** and verify `tb_top.v` is listed as the simulation top.
2. Copy `firmware/firmware.mem` to the xsim working directory (see tip above).
3. Click **Run Simulation → Run Behavioral Simulation**.
4. Observe the **Tcl Console** for `$display` output:

```
====================================================
  picouC ATtiny204 - Phase 1 Testbench
====================================================
[200 ns] RESET released - CPU booting...
[xxx ns] PASS: Boot LED (LD0) is ON.
[xxx ns] PASS: UART TX activity detected - banner transmitting.
[xxx ns] SPI: CS (PA0) asserted LOW
[xxx ns] SPI: CS (PA0) de-asserted, MOSI byte = 0xAB
[xxx ns] TWI: START condition detected
[xxx ns] PASS: Echo received on UART TX after sending 'H'.
====================================================
  ALL PHASE 1 TESTS COMPLETED
====================================================
```

---

## 8. Implementing on Hardware

1. In Vivado, click **Run Synthesis** → wait for completion.
2. Click **Run Implementation** → wait for completion.
3. Click **Generate Bitstream** → wait.
4. Click **Open Hardware Manager** → **Open Target** → **Auto Connect**.
5. Click **Program Device** and select the generated `.bit` file.
6. The Basys3 **DONE** LED (top-right) will light up when programming is complete.
7. **LD0** will light up after the CPU boots and executes the first few instructions.

---

## 9. Using the Board

### UART / PC Terminal

Connect with a serial terminal at **9600 8N1**. The Basys3 USB cable provides the COM port.

```
Port:     COMx  (check Device Manager)
Baud:     9600
Data:     8 bits
Parity:   None
Stop:     1 bit
Flow:     None
```

You should see:
```
========================================
  picouC ATtiny204 Replica - BOOTED!
  RISC-V PicoRV32 @ 100MHz
  UART: PA6(TX) PA7(RX) / Pmod JC
  SPI:  PA0(CS) PA1(MOSI) PA2(MISO) PA3(SCK)
  TWI:  PA2(SDA) PA3(SCL)
========================================
```

Type any character and it will be echoed back. The firmware also prints GPIO switch state every ~100ms.

> [!NOTE]
> The default UART RX (PA7) is on Pmod JC pin 8. To type from your PC keyboard, bridge **Basys3 UART RX** (pin B18 side) to **JC8** with a jumper wire, or use PORTMUX to switch UART to PA1/PA2.

### Connecting Sensors (Pmod JC)

**SPI device (e.g. SPI flash, display):**
```
PA0 (JC1) → CS
PA1 (JC2) → MOSI
PA2 (JC3) → MISO
PA3 (JC4) → SCK
```

**I2C sensor (e.g. LM75, BME280):**
```
PA2 (JC3) → SDA  (pull-up already enabled)
PA3 (JC4) → SCL  (pull-up already enabled)
```

**General GPIO:**
```
PA0–PA3, PA6, PA7 — any pin not claimed by a peripheral
Configure PORTA.DIR to set direction
```

### Slide Switches
- `SW0` → readable at address `0x10000074`, bit 0
- `SW1` → readable at address `0x10000074`, bit 1

Press **BTNC** (center button) to reset the CPU.

---

## 10. Writing Your Own Firmware

Create your C file in `program/`. The headers and register map are:

```c
#include <stdint.h>

#define PORTA_OUT  (*((volatile uint32_t*)0x10000000))
#define PORTA_DIR  (*((volatile uint32_t*)0x10000004))
#define PORTA_IN   (*((volatile uint32_t*)0x10000008))
#define PORTMUX    (*((volatile uint32_t*)0x10000010))
#define REG_TIMER  (*((volatile uint32_t*)0x10000020))
#define REG_WDT    (*((volatile uint32_t*)0x10000030))
#define REG_UART   (*((volatile uint32_t*)0x10000040))
#define REG_SPI    (*((volatile uint32_t*)0x10000050))
#define REG_TWI_D  (*((volatile uint32_t*)0x10000060))
#define REG_TWI_ST (*((volatile uint32_t*)0x10000064))
#define REG_TWI_SP (*((volatile uint32_t*)0x10000068))
#define LED_BOOT   (*((volatile uint32_t*)0x10000070))
#define GPIO_SW    (*((volatile uint32_t*)0x10000074))

int main(void) {
    LED_BOOT = 1;         // Turn on boot LED
    PORTA_DIR = 0b010000; // Set PA6 (bit4) as output
    PORTA_OUT = 0b010000; // Drive PA6 HIGH
    while(1) {
        REG_WDT = 1;      // Pet watchdog
    }
}
```

After editing, re-run `build.bat` and re-simulate or re-implement.

---

## 11. PORTMUX Configuration

Write to address `0x10000010` to reconfigure peripheral routing:

| Bit | Name | 0 (Default) | 1 (Alt) |
|---|---|---|---|
| 0 | USART route | TX=PA6, RX=PA7 | TX=PA1, RX=PA2 |
| 1 | SPI route | MOSI=PA1, MISO=PA2 | MOSI=PA6, MISO=PA7 |

**Example — swap UART to PA1/PA2:**
```c
PORTMUX = (1 << 0); // USART_ALT
```

> [!WARNING]  
> TWI (I2C) always uses PA2(SDA) and PA3(SCL) and cannot be remapped.

---

## 12. Peripheral Reference

### USART (0x10000040)
| Operation | Action |
|---|---|
| Write `[7:0]` | Send byte over TX |
| Read `[8]` | TX ready flag (1 = can write) |
| Read `[16]` | RX valid flag (1 = byte received) |
| Read `[7:0]` | Received byte (clears RX valid on read) |

### SPI Master (0x10000050)
| Operation | Action |
|---|---|
| Write `[7:0]` | Start SPI transfer, send MOSI byte |
| Read `[8]` | Ready flag (1 = idle) |
| Read `[7:0]` | Last MISO byte received |

### TWI / I2C (0x10000060–0x10000068)
| Address | Operation |
|---|---|
| `0x10000060` | Write byte to SDA shift |
| `0x10000064` | Write 1 → generate START |
| `0x10000068` | Write 1 → generate STOP |
| `0x10000060` read `[0]` | Ready flag |

### Watchdog (0x10000030)
Write any value to reset the ~1-second countdown. If not written within ~1s, the CPU resets.

---

## 13. Troubleshooting

| Problem | Likely Cause | Fix |
|---|---|---|
| LD0 never lights | Firmware not loaded / clock missing | Check `firmware.mem` path in simulation; verify 100MHz clock constraint |
| No UART output | Wrong COM port or baud | Open Device Manager, check COMx; set 9600 8N1 |
| Simulation hangs | `firmware.mem` missing from xsim dir | Copy file to sim working directory |
| `[ERROR] Blackbox` in synthesis | picoRV32 not in project | Re-source `create_project.tcl` |
| Testbench compile error on `join_any` | File type not set to SystemVerilog | Set tb_top.v file type in Vivado Sources panel |
| WDT keeps resetting | Firmware not petting WDT | Write to `0x10000030` in every loop |
