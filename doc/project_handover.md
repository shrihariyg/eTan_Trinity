# picouC eTan Trinity (TRNT-204) — Complete Project Handover
**Brand:** eTan Microelectronics  
**Product:** Trinity TRNT-204 — RISC-V ATtiny204 Replica  
**Platform:** Digilent Basys3 (Artix-7 XC7A35T)  
**Tool:** Vivado 2020.1 + RISC-V GCC (`riscv-none-elf-gcc`)  
**Date:** 2026-05-28

---

## 1. Project Goal

Implement a functional replica of the **Microchip ATtiny204 microcontroller** on a Basys3 FPGA board using the **PicoRV32 RISC-V soft-core CPU**. The result is a fully programmable, testable microcontroller with real digital peripherals:

- Full 8-pin PA port (PA0–PA7 subset) exposed on **Pmod JC**
- USART0 connected to the **onboard USB-UART bridge** (type to the CPU from any PC terminal)
- SPI master, TWI (I²C) master
- Boot status LED, GPIO slide switches
- Firmware loaded from a `.mem` file (no external programmer needed)
- Full behavioural simulation testbench in Vivado

---

## 2. Architecture Overview

```
┌─────────────────────────────────────────────────────────────┐
│                    Basys3 FPGA (XC7A35T)                    │
│                                                             │
│  ┌──────────┐   32-bit Memory Bus   ┌───────────────────┐  │
│  │ PicoRV32 │◄─────────────────────►│    top.v (SoC)    │  │
│  │  RV32IM  │   mem_valid/ready     │                   │  │
│  │  @100MHz │   mem_addr [31:0]     │  ┌─────────────┐  │  │
│  └──────────┘   mem_wdata/rdata     │  │  BRAM 4KB   │  │  │
│                                     │  │ firmware.mem│  │  │
│  ┌──────────────────────────────┐   │  └─────────────┘  │  │
│  │      PORTMUX Controller      │   │  ┌─────────────┐  │  │
│  │  PA0─PA7 ↔ SPI/UART/TWI/GPIO│   │  │ PORTA regs  │  │  │
│  └──────┬───────────────────────┘   │  │ DIR/OUT/IN  │  │  │
│         │                           │  └─────────────┘  │  │
│   ┌─────▼──────────────────────┐    │  ┌─────────────┐  │  │
│   │       Pmod JC (6 pins)     │    │  │simple_uart  │  │  │
│   │ PA0 PA1 PA2 PA3 PA6 PA7    │    │  │  spi_master │  │  │
│   └────────────────────────────┘    │  │  i2c_master │  │  │
│                                     │  │  hw_timer   │  │  │
│  ┌───────────┐  ┌───────────────┐   │  │  WDT        │  │  │
│  │  USB-UART │  │  Onboard LEDs │   │  └─────────────┘  │  │
│  │  Bridge   │  │  LD0=boot LED │   └───────────────────┘  │
│  │ A18 / B18 │  │  SW0/SW1=GPIO │                          │
│  └───────────┘  └───────────────┘                          │
└─────────────────────────────────────────────────────────────┘
```

---

## 3. Repository Layout

```
picouC_ATtiny204/
├── create_project.tcl        ← Vivado project automation (source this first)
├── Makefile                  ← Optional make targets
├── linker.ld                 ← RISC-V linker script (BRAM at 0x0, sp=0x1000)
├── start.S                   ← Minimal startup (set sp, call main, halt)
│
├── src/
│   ├── rtl/
│   │   ├── top.v             ← TOP-LEVEL SoC (CPU + all peripherals + PORTMUX)
│   │   ├── picorv32.v        ← PicoRV32 CPU core (Clifford Wolf, MIT licence)
│   │   ├── uart.v            ← Full-duplex USART (TX+RX, 9600 baud default)
│   │   ├── spi_master.v      ← SPI master (Mode 0, 8-bit, ~3 MHz @ 100MHz clk)
│   │   └── i2c_master.v      ← TWI/I²C master (open-drain, sda_out/sda_oe model)
│   ├── tb/
│   │   └── tb_top.v          ← Phase 1 SystemVerilog testbench (set as SV in Vivado)
│   └── xdc/
│       └── basys3.xdc        ← Basys3 pin constraints (all PA pins + UART bridge)
│
├── program/
│   └── main.c                ← C firmware source
│
├── firmware/
│   ├── build.bat             ← Windows build script (GCC → .elf → .bin → .mem)
│   ├── firmware.mem          ← Compiled hex words (loaded by $readmemh in top.v)
│   ├── firmware.elf          ← ELF binary (for objdump/gdb)
│   ├── firmware.bin          ← Raw binary
│   └── firmware.hex          ← Intel hex
│
└── doc/
    ├── README.md             ← Project overview and quick-start
    ├── user_manual.md        ← eTan Trinity user manual (full peripheral guide)
    ├── trinity_datasheet.md  ← eTan Trinity TRNT-204 datasheet (branded)
    ├── trinity_datasheet.pdf ← Generated PDF version
    ├── generate_pdf.py       ← PDF generator (reportlab)
    ├── walkthrough.md        ← Development walkthrough
    └── [reference PDFs]      ← ATtiny204 datasheet, Basys3 reference manual
```

---

## 4. Memory Map

| Address Range | Size | Description |
|---------------|------|-------------|
| `0x00000000` – `0x00000FFF` | 4 KB | **BRAM** — firmware (`$readmemh("firmware.mem")`) |
| `0x10000000` | 4 B | `PORTA.OUT` — GPIO drive value (bits [5:0] = PA0–PA3, PA6, PA7) |
| `0x10000004` | 4 B | `PORTA.DIR` — GPIO direction (1=output, 0=input) |
| `0x10000008` | 4 B | `PORTA.IN` — physical pin state (read-only, 2-cycle synchronised) |
| `0x10000010` | 4 B | `PORTMUX.CTRLB` — bit0=USART alt, bit1=SPI alt |
| `0x10000020` | 4 B | `HW_TIMER` — free-running 32-bit counter @ 100 MHz |
| `0x10000030` | 4 B | `WDT` — write any value to reset 1-second watchdog |
| `0x10000040` | 4 B | `USART` — W: TX byte; R[16]=rx_valid, R[8]=tx_ready, R[7:0]=rx_data |
| `0x10000050` | 4 B | `SPI` — W: MOSI byte (starts transfer); R[8]=ready, R[7:0]=MISO |
| `0x10000060` | 4 B | `TWI_DATA` — write byte to I²C |
| `0x10000064` | 4 B | `TWI_START` — write 1 to issue START condition |
| `0x10000068` | 4 B | `TWI_STOP` — write 1 to issue STOP condition |
| `0x10000070` | 4 B | `LED_BOOT` — write 1 to illuminate LD0 |
| `0x10000074` | 4 B | `GPIO_SW` — read slide switches SW[1:0] (read-only) |

---

## 5. PA Pin / PORTMUX / Pmod JC Mapping

| `pa[]` | ATtiny204 Pin | Default Function | Alt (PORTMUX) | Pmod JC | Basys3 FPGA Pin |
|--------|---------------|-----------------|---------------|---------|-----------------|
| `[0]` | PA0 | SPI_CS (always output) | — | **JC1** | K17 |
| `[1]` | PA1 | SPI_MOSI | UART_TX | **JC2** | M18 |
| `[2]` | PA2 | SPI_MISO / TWI_SDA | UART_RX | **JC3** | N17 |
| `[3]` | PA3 | SPI_SCK / TWI_SCL (muxed) | — | **JC4** | P18 |
| `[4]` | PA6 | UART_TX (default) | SPI_MOSI | **JC7** | L17 |
| `[5]` | PA7 | UART_RX (default) | SPI_MISO | **JC8** | M19 |

### Onboard Connections

| Signal | Basys3 | FPGA Pin | Function |
|--------|--------|----------|----------|
| `clk` | Oscillator | W5 | 100 MHz system clock |
| `resetn` | BTNC | U18 | Active-low reset (centre button) |
| `led_boot` | LD0 | U16 | Boot status LED |
| `sw_gpio[0]` | SW0 | V17 | GPIO input switch 0 |
| `sw_gpio[1]` | SW1 | V16 | GPIO input switch 1 |
| `uart_tx_pin` | USB-UART TX | A18 | To PC terminal |
| `uart_rx_pin` | USB-UART RX | B18 | From PC terminal |

> **TWI pullups:** PA2 (SDA) and PA3 (SCL) have `PULLUP true` in the XDC. For external I²C sensors connect on Pmod JC3/JC4 with a 4.7kΩ pullup to 3.3V.

---

## 6. PORTMUX Routing Logic

The PORTMUX `always @(*)` block in `top.v` implements mutually-exclusive peripheral routing:

```
PORTMUX.CTRLB[0] = 0 (default):  UART TX → PA6(JC7),  UART RX ← PA7(JC8)
PORTMUX.CTRLB[0] = 1 (alt):      UART TX → PA1(JC2),  UART RX ← PA2(JC3)

PORTMUX.CTRLB[1] = 0 (default):  SPI MOSI → PA1(JC2),  MISO ← PA2(JC3)
PORTMUX.CTRLB[1] = 1 (alt):      SPI MOSI → PA6(JC7),  MISO ← PA7(JC8)

PA3 (shared SPI_SCK / TWI_SCL):
  When SPI CS is LOW  (transfer in progress) → PA3 = SPI_SCK
  When SPI CS is HIGH (SPI idle)             → PA3 = TWI_SCL
  (matches real ATtiny204 mutual-exclusion behaviour)

USB-UART bridge (A18/B18) always mirrors the default UART route.
```

---

## 7. RTL Module Details

### `top.v` — SoC Top Level
- Instantiates PicoRV32 with `ENABLE_MUL=1`, `ENABLE_DIV=1`
- Combinational memory read (no wait state — `mem_ready = 1` always)
- BRAM as `reg [31:0] memory [0:1023]` initialised with `$readmemh`
- All peripheral registers reset on `negedge resetn` (no X propagation)
- PORTMUX combinational block with correct priority and PA3 mux

### `uart.v` — USART0
- Full-duplex, 9600 baud default (`CLK_FREQ=100_000_000`, `BAUD=9600`)
- Parameters: `CLK_FREQ` and `BAUD` (change for any baud rate)
- TX: shift-register + bit counter, `ready` goes low during transmission
- RX: start-bit detection with oversampling, `rx_valid` flag + `read_rx` clear

### `spi_master.v` — SPI0
- Mode 0 (CPOL=0, CPHA=0), 8-bit MSB-first
- 3-state FSM: setup MOSI → rising SCK → falling SCK
- Clock divider: ~11 clock cycles per phase = ~3 MHz @ 100 MHz
- `cs` (PA0) auto-asserts on write, deasserts after 8 bits
- `ready` flag for CPU polling

### `i2c_master.v` — TWI0
- Open-drain model: `sda_out` + `sda_oe` (not inout — correct for FPGA)
- `scl` driven directly (PA3 via PORTMUX mux)
- CPU interface: `wr_en` (data), `start_cond`, `stop_cond` strobes
- `ready` flag for polling

### `picorv32.v` — CPU
- PicoRV32 (Clifford Wolf) — RV32IM
- ~4–6 cycles per instruction average
- 4KB BRAM at address 0x0, stack at 0x1000
- No interrupts in Phase 1 (CPUINT planned for Phase 2)

---

## 8. Firmware

### Build
```bat
cd firmware
build.bat
```
Requires `riscv-none-elf-gcc` on PATH (e.g. from xPack RISC-V GCC).

**Build command:**
```
riscv-none-elf-gcc -mabi=ilp32 -march=rv32im -Os -ffreestanding -nostdlib \
  -T ../linker.ld ../start.S ../program/main.c -o firmware.elf
riscv-none-elf-objcopy -O binary firmware.elf firmware.bin
python (bin → hex words) → firmware.mem
```

### Firmware Behaviour (`main.c`)
1. `PORTMUX = 0` — default routing
2. `PORTA_DIR = 0` — all inputs (peripherals override)
3. `LED_BOOT = 1` — lights LD0 (CPU alive signal)
4. `uart_print(banner)` — prints boot banner to USB-UART at 9600 baud
5. `spi_transfer(0xAB)` — SPI loopback test (bridge JC2→JC3 for MOSI→MISO)
6. `twi_write_byte(0x90, 0x00)` — TWI write to address 0x48 (LM75 style)
7. **Main loop** (forever):
   - Pet WDT every cycle
   - Echo any received UART byte (+ `\n` after `\r`)
   - Every 100ms (`REG_TIMER - last > 10_000_000`): print switch state + PORTA.IN + periodic SPI byte

### Linker Script (`linker.ld`)
```
FLASH (rx)  : ORIGIN = 0x00000000, LENGTH = 4K   (BRAM)
RAM   (rwx) : ORIGIN = 0x00000800, LENGTH = 2K   (upper BRAM half)
```

---

## 9. Simulation (Phase 1 Testbench)

### Setup
1. Open Vivado → **Tools → Run Tcl Script** → `create_project.tcl`
2. This: creates project, adds all RTL/TB/XDC files, sets `tb_top` as SV, copies `firmware.mem`
3. **Flow → Run Simulation → Run Behavioral Simulation**
4. In Tcl Console: `run 1000ns` then `run 100ms`

### Tests

| Test | Mechanism | Expected Result |
|------|-----------|----------------|
| **Boot LED** | `wait(led_boot === 1)` | HIGH within ~2µs |
| **UART TX** | `uart_rx_capture()` with idle-wait | `\r` = 0x0D as first banner byte |
| **SPI CS** | `@(negedge pa[0])` | CS goes low at ~30ms |
| **SPI data** | Sample MOSI on SCK rising edges (PA3) | 0xAB captured |
| **TWI START** | SDA falls while SCL is HIGH | Detected during `twi_write_byte(0x90,0x00)` |
| **UART echo** | Inject `'H'` on PA7, capture on TX | `'H'` echoed back |

### Key Testbench Notes
- File type **must be set to SystemVerilog** in Vivado (required for `automatic` tasks, `join_any`, `disable fork`)
- `$timeformat(-9, 0, " ns", 12)` — all times display in nanoseconds
- `uart_rx_capture` waits for idle before start bit — prevents false triggers on data-bit edges
- `firmware.mem` is auto-copied to the xsim working directory by `create_project.tcl`

---

## 10. Bugs Found and Fixed

| # | File | Bug | Fix |
|---|------|-----|-----|
| 1 | `i2c_master.v` | `sda_out <= 0` — procedural assign to wire in reset block | Changed to `sda_out_reg <= 0` |
| 2 | `top.v` | Old port list (`sw[15:0]`, `led[15:0]`, `tx`, `inout i2c_sda`) — file never overwritten | Full rewrite with `Overwrite=true` |
| 3 | `top.v` | PA3 assigned twice in `always @(*)` — `i2c_scl_wire` always won over `spi_sck_wire` | Proper CS-based mux: when `!spi_cs_wire` → SCK, else → SCL |
| 4 | `top.v` | No reset for `portmux`, `porta_dir`, `porta_out` → X propagation → `@(negedge pa[0])` never fired | Added `or negedge resetn` + reset initialisation for all regs |
| 5 | `top.v` | `pa_sync1/pa_sync2` not reset → X on `uart_rx_wire` | Reset to `6'h3F` (all-1s = pullup idle) |
| 6 | `tb_top.v` | `%0t` prints picoseconds with `1ns/1ps` timescale (labelled "ns" incorrectly) | `$timeformat(-9, 0, " ns", 12)` |
| 7 | `tb_top.v` | `uart_rx_capture` fired on data-bit negedges → captured `0xEA` × 18 for `'='` chars | Added `if (uart_tx_pin !== 1) @(posedge uart_tx_pin)` before `@(negedge)` |
| 8 | `tb_top.v` | Duplicate signal declarations block injected | Removed duplicates |

---

## 11. Simulation Timing Budget

At 9600 baud, 100MHz clock:

| Event | Simulation Time |
|-------|----------------|
| Reset released | 0 |
| CPU executes start.S + first 3 writes | ~1–2 µs |
| `LED_BOOT = 1` | ~2 µs |
| First UART TX byte (start of banner) | ~2 µs |
| SPI `spi_transfer(0xAB)` fires | ~30 ms |
| TWI `twi_write_byte(0x90,0x00)` | ~32 ms |
| Full 268-char banner completes | ~280 ms |
| First periodic loop tick (~100ms interval) | ~135 ms |

> **Speed-up tip for simulation:** Change `BAUD = 9600` → `BAUD = 1_000_000` in both `uart.v` and `tb_top.v` localparam. The banner then takes ~3ms instead of 280ms — **100× faster** with no logic change.

---

## 12. How to Flash to Physical Board

1. In Vivado: **Flow → Generate Bitstream**
2. Connect Basys3 via USB
3. **Flow → Open Hardware Manager → Program Device**
4. Load `picouC_ATtiny204/picouC_ATtiny204.runs/impl_1/top.bit`
5. Open any serial terminal (PuTTY, TeraTerm) at **9600 8N1** on the Basys3 COM port
6. Press **BTNC** (centre button) to reset the CPU
7. You should see the boot banner appear. Type characters — they echo back.

> **Note:** The `.mem` file is compiled into the bitstream via `$readmemh` in `top.v`. To update firmware, recompile with `build.bat`, re-run synthesis, and re-flash.

---

## 13. Documentation

| Document | Location | Description |
|----------|----------|-------------|
| This file | `simulation_handover.md` | Complete project handover |
| Project README | `doc/README.md` | Quick start and overview |
| User Manual | `doc/user_manual.md` | Full peripheral programming guide |
| Datasheet | `doc/trinity_datasheet.md` / `.pdf` | eTan TRNT-204 branded datasheet |
| Simulation notes | `simulation_handover.md` (previous) | Phase 1 bug analysis |
| ATtiny204 DS | `doc/ATtiny202-204-402-404-406-DataSheet-DS40002318A.pdf` | Official Microchip reference |
| Basys3 RM | `doc/Basys3_rm_8_22_2014.pdf` | Board reference manual |

---

## 14. Phase 2 Roadmap (Not Yet Implemented)

| Feature | Description | Priority |
|---------|-------------|----------|
| **CPUINT** | PicoRV32 interrupt controller — map UART RX, timer overflow, SPI complete to IRQ lines | High |
| **Full USART** | Interrupt-driven RX FIFO, parity checking, framing error detection | High |
| **TCA Timer** | 16-bit timer/counter with PWM output on PA6 (mapped to Pmod or Basys3 LED) | Medium |
| **TCB Timer** | Input capture mode (measure pulse width on PA pin) | Medium |
| **EVSYS** | Event routing matrix (peripheral→peripheral triggers without CPU) | Medium |
| **NVM** | Non-volatile memory emulation in BRAM upper half | Low |
| **Seven-Segment** | Drive Basys3 onboard 7-seg display as a peripheral register | Low |
| **Synthesis** | Close timing, generate bitstream, validate on real board | High |

---

## 15. Known Limitations

1. **No interrupts yet** — all peripherals are polled. CPU burns cycles in `while (!(REG_UART & UART_TX_READY))` busy-loops.
2. **UART RX from PC** — `uart_rx_pin` (B18 USB-UART) is ANDed with PA7 (Pmod). For PC→CPU path to work, either bridge JC8 to the Basys3 RX pad physically, or modify `top.v` to use only `uart_rx_pin`.
3. **SPI speed** — ~3 MHz at 100 MHz clock (11 cycles/phase). Configurable by changing `clk_div` compare in `spi_master.v`.
4. **TWI speed** — not parameterised; SCL period depends on i2c_master state machine timing. Not validated against 100kHz/400kHz standards.
5. **WDT** — fires after exactly 1 second (100M cycles). `delay_ticks()` pets it internally. Long prints at 9600 baud risk not petting the WDT in time if the loop stalls.
6. **4KB BRAM limit** — firmware must fit in 1024×32-bit words. Current firmware uses ~270 words (~25% utilised).
7. **No hardware multiply in bootloader** — PicoRV32 `ENABLE_MUL=1` but the BRAM is too small for complex math libraries.

---

*eTan Microelectronics — Trinity TRNT-204 — Built with ❤️ on Basys3*
