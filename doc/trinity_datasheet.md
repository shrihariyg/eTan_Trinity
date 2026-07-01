# eTan Trinity (TRNT-204)
## Product Datasheet
**Revision A — May 2026**

---

```
  ┌────────────────────────────────────────────────────────────────┐
  │                                                                │
  │              eTan Semiconductor Corporation                    │
  │                                                                │
  │         T R I N I T Y   8-Pin RISC-V Microcontroller           │
  │                   Product Number: TRNT-204                     │
  │                                                                │
  │      ┌─────────────────────────────────────────────┐           │
  │      │  PA7 ─[1]        [8]─ VDD                   │           │
  │      │  PA6 ─[2]        [7]─ PA0/UPDI              │           │
  │      │  GND ─[3]        [6]─ PA3                   │           │
  │      │  PA1 ─[4]        [5]─ PA2                   │           │
  │      └─────────────────────────────────────────────┘           │
  │                     SOIC-8 Package                             │
  │                                                                │
  └────────────────────────────────────────────────────────────────┘
```

---

## 1. Features

- **RISC-V RV32IM** Harvard-architecture soft-core CPU
- **100 MHz** system clock (FPGA implementation)
- **4 KB** in-system programmable Block RAM (BRAM)
- **6 programmable I/O pins** — PA0, PA1, PA2, PA3, PA6, PA7
- **Full-duplex USART** with baud rate generator, 9600–115200 baud
- **SPI master** — 8-bit, SPI Mode 0
- **TWI / I2C master** — 7-bit addressing, START/STOP/byte-write
- **PORTA controller** — DIR, OUT, IN registers (datasheet-compatible addresses)
- **PORTMUX** — firmware-selectable peripheral-to-pin routing
- **32-bit hardware timer** — free-running @ system clock
- **Watchdog timer** — ~1 s CPU reset if not petted
- **Boot status indicator** — dedicated boot-OK output pin
- **2 dedicated GPIO inputs** (slide-switch, debug use)
- Operating voltage: **3.3 V** (FPGA I/O bank)

---

## 2. Pin Configuration

### Pin Diagram (SOIC-8 / Pmod Mapping)

```
              eTan Trinity TRNT-204
         ┌─────────────────────────────┐
  PA7 ───┤ 1                         8 ├─── VDD (3.3V)
  PA6 ───┤ 2         TRNT-204        7 ├─── PA0 (UPDI / SPI_CS / GPIO)
  GND ───┤ 3                         6 ├─── PA3 (SPI_SCK / TWI_SCL / GPIO)
  PA1 ───┤ 4                         5 ├─── PA2 (SPI_MISO / TWI_SDA / GPIO)
         └─────────────────────────────┘
```

### Pin Description Table

| Pin # | Name | Type | Default Alternate Function | Secondary Alternate |
|---|---|---|---|---|
| 1 | **PA7** | I/O | USART0 RX | SPI0 MISO (alt) |
| 2 | **PA6** | I/O | USART0 TX | SPI0 MOSI (alt) |
| 3 | **GND** | PWR | Ground | — |
| 4 | **PA1** | I/O | SPI0 MOSI | USART0 TX (alt) |
| 5 | **PA2** | I/O | SPI0 MISO / TWI SDA | USART0 RX (alt) |
| 6 | **PA3** | I/O | SPI0 SCK / TWI SCL | GPIO |
| 7 | **PA0** | I/O | SPI0 CS / UPDI | GPIO |
| 8 | **VDD** | PWR | 3.3 V supply | — |

---

## 3. Block Diagram

```
                        eTan Trinity — Internal Architecture
  ┌─────────────────────────────────────────────────────────────────────────┐
  │                                                                         │
  │  ┌─────────────────┐     32-bit Memory Bus       ┌────────────────────┐ │
  │  │                 │ ←──────────────────────────►│   BRAM (4 KB)      │ │
  │  │  PicoRV32 CPU   │                             │   (firmware.mem)   │ │
  │  │  RV32IM @ 100MHz│                             └────────────────────┘ │
  │  │                 │                                                    │
  │  │  resetn, clk    │     Peripheral Bus (memory-mapped I/O)             │
  │  └────────┬────────┘                                                    │
  │           │                                                             │
  │   ┌───────┴───────────────────────────────────────────────────────┐     │
  │   │                    Peripheral Bus                             │     │
  │   └──┬──────┬──────┬──────┬──────┬──────┬──────┬──────┬───────────┘     │
  │      │      │      │      │      │      │      │      │                 │
  │   PORTA  PORTMUX TIMER  WDT   USART   SPI   TWI  BOOT LED               │
  │   DIR/OUT  CTRLB  32-bit ~1s   9600b  8-bit  7-bit  (output)            │
  │   IN latch                FD    M0    START                             │
  │      │                    │      │      │                               │
  │   ┌──▼──────────────── PORTMUX ─────────────────────────────────┐       │
  │   │  PA0   PA1   PA2   PA3   PA6   PA7                          │       │
  │   └──┬─────┬─────┬─────┬─────┬─────┬────────────────────────────┘       │
  │      │     │     │     │     │     │                                    │
  └──────┼─────┼─────┼─────┼─────┼─────┼────────────────────────────────────┘
         │     │     │     │     │     │
   (Physical I/O pins — Pmod JC connector / SOIC-8 package)
```

---

## 4. Memory Map

| Address | Register | Access | Description |
|---|---|---|---|
| `0x00000000`–`0x00000FFF` | BRAM | R/W | 4 KB firmware |
| `0x10000000` | `PORTA.OUT` | R/W | GPIO output value (bits [5:0]) |
| `0x10000004` | `PORTA.DIR` | R/W | Pin direction (1=out, 0=in, bits [5:0]) |
| `0x10000008` | `PORTA.IN` | R | Physical pin state latch |
| `0x10000010` | `PORTMUX.CTRLB` | R/W | Peripheral routing (bits [1:0]) |
| `0x10000020` | `TCA` Timer | R | Free-running 32-bit counter |
| `0x10000030` | `WDT` | W | Write any value to pet watchdog |
| `0x10000040` | `USART.DATA` | R/W | Write=TX byte; Read[16]=RX valid, [8]=TX ready, [7:0]=RX data |
| `0x10000050` | `SPI.DATA` | R/W | Write=MOSI; Read[8]=ready, [7:0]=MISO |
| `0x10000060` | `TWI.DATA` | W | Write byte to TWI shift register |
| `0x10000064` | `TWI.START` | W | Write 1 → generate START condition |
| `0x10000068` | `TWI.STOP` | W | Write 1 → generate STOP condition |
| `0x10000070` | `LED_BOOT` | W | Write 1 → assert boot OK indicator |
| `0x10000074` | `GPIO_SW` | R | Read slide switches [1:0] |

---

## 5. PORTA Register Description

### 5.1 PORTA.DIR — `0x10000004`

Controls the data direction of each PA pin. Corresponds to ATtiny204 PORTA.DIR.

| Bit | 5 | 4 | 3 | 2 | 1 | 0 |
|---|---|---|---|---|---|---|
| Pin | PA7 | PA6 | PA3 | PA2 | PA1 | PA0 |
| 1 = Output, 0 = Input |

> [!NOTE]
> When a peripheral (USART, SPI, TWI) is routed to a pin, its direction overrides PORTA.DIR for that pin.

### 5.2 PORTA.OUT — `0x10000000`

Sets the output value when DIR=1. Reads back the current drive value.

### 5.3 PORTA.IN — `0x10000008`

Latched physical pin state. Updated every clock cycle from the synchronized input.

---

## 6. PORTMUX Register

### PORTMUX.CTRLB — `0x10000010`

| Bit | Name | 0 | 1 |
|---|---|---|---|
| 0 | USART0 | TX=PA6, RX=PA7 (default) | TX=PA1, RX=PA2 (alt) |
| 1 | SPI0 | MOSI=PA1, MISO=PA2, SCK=PA3, CS=PA0 (default) | MOSI=PA6, MISO=PA7, SCK=PA3, CS=PA0 (alt) |

> [!NOTE]
> TWI always uses PA2 (SDA) and PA3 (SCL) regardless of PORTMUX.

---

## 7. USART Peripheral

The USART is a **full-duplex** asynchronous serial interface.

### Functional Description
- **Baud Rate**: Fixed at 9600 baud (configurable at synthesis time via `CLK_FREQ`/`BAUD` parameters in `uart.v`)
- **Frame format**: 1 start bit, 8 data bits, 1 stop bit (8N1)
- **RX**: Double-synchronized input, mid-bit sampling, automatic `rx_valid` flag
- **TX**: Start/data/stop state machine, `tx_ready` flag

### Programming Model

```c
// Transmit a byte
while (!(REG_UART & (1<<8)));  // poll TX ready
REG_UART = 0x41;               // send 'A'

// Receive a byte (polling)
uint32_t u;
do { u = REG_UART; } while (!(u & (1<<16)));  // poll RX valid
char c = u & 0xFF;             // extract byte (clears RX valid)
```

---

## 8. SPI Peripheral

The SPI master operates in **Mode 0** (CPOL=0, CPHA=0), MSB first.

### Programming Model

```c
// Initiate transfer
REG_SPI = 0xAB;                    // write MOSI byte → starts transfer
while (!(REG_SPI & (1<<8)));       // poll ready
uint8_t miso = REG_SPI & 0xFF;     // read MISO byte
```

---

## 9. TWI / I2C Peripheral

### Programming Model

```c
// Write 1 byte to device at address 0x48
REG_TWI_ST = 1;       // generate START
REG_TWI_D  = 0x90;    // address (0x48 << 1) | WRITE
REG_TWI_D  = 0x00;    // register pointer byte
REG_TWI_SP = 1;       // generate STOP
```

---

## 10. Watchdog Timer

The WDT uses a 32-bit up-counter. If the counter exceeds `0x05F5E100` (~100,000,000 cycles = 1 second at 100 MHz) without being reset, it asserts `wdt_reset`, pulling the CPU's `resetn` low.

**Reset the WDT** by writing any value to `0x10000030`:
```c
REG_WDT = 1;
```

---

## 11. Electrical Characteristics

| Parameter | Min | Typ | Max | Unit |
|---|---|---|---|---|
| Supply Voltage (VDD) | 3.0 | 3.3 | 3.6 | V |
| I/O Logic High (VOH) | 2.4 | 3.3 | — | V |
| I/O Logic Low (VOL) | — | 0.0 | 0.4 | V |
| Operating Frequency | — | 100 | 100 | MHz |
| BRAM Size | — | 4 | — | KB |
| I/O Source Current | — | 16 | 24 | mA |

> [!WARNING]
> These are FPGA I/O parameters, not silicon. Actual drive strength depends on the Xilinx Artix-7 LVCMOS33 I/O standard.

---

## 12. Application Examples

### 12.1 Blinking an LED on PA0

```c
PORTMUX  = 0;               // default routing
PORTA_DIR = 0b000001;       // PA0 = output
while(1) {
    PORTA_OUT ^= 0b000001;  // toggle PA0
    delay_ticks(50000000);  // ~0.5s
    REG_WDT = 1;
}
```

### 12.2 Reading a Temperature Sensor via TWI (LM75)

```c
// Point to temperature register
REG_TWI_ST = 1;    REG_TWI_D = 0x90;  REG_TWI_D = 0x00;  REG_TWI_SP = 1;
// Read 2 bytes (repeated start + address with R bit)
REG_TWI_ST = 1;    REG_TWI_D = 0x91;  // 0x48<<1 | READ
// ... (read via ACK/NACK handling in full TWI driver)
REG_TWI_SP = 1;
```

### 12.3 Switching UART to Alt Pins (PA1/PA2)

```c
PORTMUX = (1 << 0);   // USART_ALT: TX→PA1, RX→PA2
// Now connect your external device to Pmod JC pins 2 (PA1) and 3 (PA2)
uart_print("Hello from alt UART!\r\n");
```

---

## 13. Ordering Information

| Part Number | Description | Package |
|---|---|---|
| **TRNT-204-FPGA** | Trinity soft-core, Basys3 target | Pmod (SOIC-8 equivalent) |
| **TRNT-204-SIM** | Vivado simulation model only | — |

---

## 14. Document Revision History

| Rev | Date | Description |
|---|---|---|
| A | May 2026 | Initial release |

---

*eTan Semiconductor Corporation. All specifications subject to change without notice.*  
*PicoRV32 CPU core: Copyright © Clifford Wolf, ISC License.*
