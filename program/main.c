/**
 * picouC ATtiny204 Replica - Demo Firmware
 *
 * Memory Map:
 *   0x10000000 = PORTA.OUT  (write GPIO out, read back)
 *   0x10000004 = PORTA.DIR  (1=output, 0=input, bits[5:0] = PA0-PA3,PA6,PA7)
 *   0x10000008 = PORTA.IN   (read physical pin state)
 *   0x10000010 = PORTMUX.CTRLB (bit0=USART alt, bit1=SPI alt)
 *   0x10000020 = HW TIMER   (read free-running counter)
 *   0x10000030 = WDT        (write any value to pet)
 *   0x10000040 = USART      (write=TX byte, read[16]=rx_valid,[8]=tx_ready,[7:0]=rx_data)
 *   0x10000050 = SPI        (write=MOSI byte, read[8]=ready,[7:0]=MISO byte)
 *   0x10000060 = TWI DATA   (write byte)
 *   0x10000064 = TWI START  (write 1 = generate START)
 *   0x10000068 = TWI STOP   (write 1 = generate STOP)
 *   0x10000070 = LED_BOOT   (write 1 to light boot LED LD0)
 *   0x10000074 = GPIO_SW    (read slide switches [1:0])
 *
 * ATtiny204 Pin Layout (Pmod JC):
 *   PA0 = JC1  (SPI_CS  / GPIO)
 *   PA1 = JC2  (SPI_MOSI/ UART_TX_alt / GPIO)
 *   PA2 = JC3  (SPI_MISO/ UART_RX_alt / TWI_SDA / GPIO)
 *   PA3 = JC4  (SPI_SCK / TWI_SCL / GPIO)
 *   PA6 = JC7  (UART_TX default / GPIO)
 *   PA7 = JC8  (UART_RX default / GPIO)
 *
 *   LD0         = Boot OK LED
 *   SW0, SW1    = GPIO inputs (also readable via PORTA.IN depending on portmux)
 */

#include <stdint.h>

// ----- Register Definitions -----
#define PORTA_OUT   (*((volatile uint32_t*)0x10000000))
#define PORTA_DIR   (*((volatile uint32_t*)0x10000004))
#define PORTA_IN    (*((volatile uint32_t*)0x10000008))
#define PORTMUX     (*((volatile uint32_t*)0x10000010))
#define REG_TIMER   (*((volatile uint32_t*)0x10000020))
#define REG_WDT     (*((volatile uint32_t*)0x10000030))
#define REG_UART    (*((volatile uint32_t*)0x10000040))
#define REG_SPI     (*((volatile uint32_t*)0x10000050))
#define REG_TWI_D   (*((volatile uint32_t*)0x10000060))
#define REG_TWI_ST  (*((volatile uint32_t*)0x10000064))
#define REG_TWI_SP  (*((volatile uint32_t*)0x10000068))
#define LED_BOOT    (*((volatile uint32_t*)0x10000070))
#define GPIO_SW     (*((volatile uint32_t*)0x10000074))

// PORTMUX bits
#define PORTMUX_USART_ALT  (1 << 0) // UART TX→PA1, RX→PA2 (instead of PA6/PA7)
#define PORTMUX_SPI_ALT    (1 << 1) // SPI MOSI→PA6, MISO→PA7 (instead of PA1/PA2)

// UART helpers
#define UART_TX_READY   (1 << 8)
#define UART_RX_VALID   (1 << 16)

void uart_putc(char c) {
    while (!(REG_UART & UART_TX_READY));
    REG_UART = (uint32_t)(uint8_t)c;
}

void uart_print(const char *s) {
    while (*s) uart_putc(*s++);
}

void uart_print_hex(uint32_t val) {
    const char *hex = "0123456789ABCDEF";
    uart_print("0x");
    for (int i = 28; i >= 0; i -= 4)
        uart_putc(hex[(val >> i) & 0xF]);
}

void delay_ticks(uint32_t ticks) {
    uint32_t start = REG_TIMER;
    while (REG_TIMER - start < ticks)
        REG_WDT = 1;
}

// Send one byte via SPI and return received byte
uint8_t spi_transfer(uint8_t data) {
    REG_SPI = data;
    while (!(REG_SPI & (1 << 8))); // wait ready
    return (uint8_t)(REG_SPI & 0xFF);
}

// Send one byte via TWI (I2C)
void twi_write_byte(uint8_t addr_rw, uint8_t data) {
    REG_TWI_ST = 1;              // START
    REG_TWI_D  = addr_rw;       // address + W
    REG_TWI_D  = data;           // data byte
    REG_TWI_SP = 1;              // STOP
}

int main(void) {
    // =========================================================
    // 1. PORTMUX: default route (UART=PA6/PA7, SPI=PA1/PA2/PA3)
    // =========================================================
    PORTMUX = 0; // default routing

    // =========================================================
    // 2. PORTA.DIR: set output pins
    //    PA6 (bit4) = TX output (managed by USART, but DIR must not fight it)
    //    All others as inputs initially – PORTMUX will override for peripherals
    // =========================================================
    PORTA_DIR = 0; // all inputs initially (peripherals override via PORTMUX)

    // =========================================================
    // 3. Boot LED ON → signals successful CPU boot
    // =========================================================
    LED_BOOT = 1;

    // =========================================================
    // 4. Greet over UART (PA6=TX on Pmod JC7 + USB-UART bridge)
    // =========================================================
    uart_print("\r\n========================================\r\n");
    uart_print("  picouC ATtiny204 Replica - BOOTED!\r\n");
    uart_print("  RISC-V PicoRV32 @ 100MHz\r\n");
    uart_print("  UART: PA6(TX) PA7(RX) / Pmod JC\r\n");
    uart_print("  SPI:  PA0(CS) PA1(MOSI) PA2(MISO) PA3(SCK)\r\n");
    uart_print("  TWI:  PA2(SDA) PA3(SCL)\r\n");
    uart_print("========================================\r\n");

    // =========================================================
    // 5. SPI loopback test (bridge PA1/MOSI -> PA2/MISO on Pmod)
    // =========================================================
    uart_print("SPI TX: 0xAB -> MISO: ");
    uint8_t miso = spi_transfer(0xAB);
    uart_print_hex(miso);
    uart_print("\r\n");

    // =========================================================
    // 6. TWI test transaction (address 0x48 = LM75 temp sensor)
    // =========================================================
    twi_write_byte(0x90, 0x00); // addr=0x48 W, reg=0x00
    uart_print("TWI: wrote to 0x48\r\n");

    // =========================================================
    // 7. Main loop
    // =========================================================
    uint32_t last_time = REG_TIMER;
    uint32_t counter   = 0;

    while (1) {
        REG_WDT = 1; // pet watchdog

        // UART RX echo
        uint32_t u = REG_UART;
        if (u & UART_RX_VALID) {
            char c = (char)(u & 0xFF);
            uart_putc(c); // echo
            if (c == '\r') uart_putc('\n');
        }

        // Periodic: every ~100ms
        if (REG_TIMER - last_time > 10000000) {
            last_time = REG_TIMER;
            counter++;

            // Read slide switches and print
            uint32_t sw = GPIO_SW & 0x3;
            uart_print("[t=");
            uart_print_hex(counter);
            uart_print("] SW=");
            uart_putc('0' + (sw & 1));
            uart_putc('0' + ((sw >> 1) & 1));
            uart_print("  PORTA.IN=");
            uart_print_hex(PORTA_IN);
            uart_print("\r\n");

            // Send periodic SPI byte
            spi_transfer((uint8_t)(counter & 0xFF));
        }
    }

    return 0;
}
