`timescale 1ns / 1ps
// =============================================================================
// picouC eTan Trinity — Top-Level SoC
// Full PORT Controller + PORTMUX + Boot LED
// =============================================================================
// Memory Map:
//   0x00000000-0x00000FFF  BRAM 4KB (firmware.mem)
//   0x10000000             PORTA.OUT  (R/W)
//   0x10000004             PORTA.DIR  (R/W, bit[5:0] = PA7,PA6,PA3,PA2,PA1,PA0)
//   0x10000008             PORTA.IN   (R)
//   0x10000010             PORTMUX.CTRLB (bit0=USART alt, bit1=SPI alt)
//   0x10000020             Timer (32-bit, R)
//   0x10000030             WDT (write any to pet)
//   0x10000040             USART (W=TX byte, R[16]=rx_valid,[8]=tx_ready,[7:0]=rx_data)
//   0x10000050             SPI   (W=MOSI,   R[8]=ready,[7:0]=MISO)
//   0x10000060             TWI data  (W)
//   0x10000064             TWI START (W=1)
//   0x10000068             TWI STOP  (W=1)
//   0x10000070             LED_BOOT  (W=1 to light LD0)
//   0x10000074             GPIO_SW   (R, bits[1:0]=sw_gpio)
// =============================================================================
// pa[0]=PA0  pa[1]=PA1  pa[2]=PA2  pa[3]=PA3  pa[4]=PA6  pa[5]=PA7
// =============================================================================

module top (
    input  clk,
    input  resetn,

    // Boot LED (onboard LD0)
    output led_boot,

    // GPIO slide switches (SW0, SW1)
    input  [1:0] sw_gpio,

    // ATtiny204 PA pins → Pmod JC
    // pa[0]=PA0 pa[1]=PA1 pa[2]=PA2 pa[3]=PA3 pa[4]=PA6 pa[5]=PA7
    inout  [5:0] pa,

    // USB-UART bridge (Basys3 onboard UART chip)
    input  uart_rx_pin,   // from USB-UART chip (B18)
    output uart_tx_pin    // to   USB-UART chip (A18)
);

// =============================================================================
// CPU Bus
// =============================================================================
wire        mem_valid;
wire        mem_instr;
wire        mem_ready_sig;
wire [31:0] mem_addr;
wire [31:0] mem_wdata;
wire [3:0]  mem_wstrb;
wire [31:0] mem_rdata;

// =============================================================================
// Watchdog (declared early — used in CPU resetn)
// =============================================================================
reg [31:0] wdt_counter;
reg        wdt_reset;

// =============================================================================
// CPU
// =============================================================================
picorv32 #(
    .ENABLE_COUNTERS(0),
    .ENABLE_MUL(1),
    .ENABLE_DIV(1),
    .STACKADDR(32'h00001000),
    .PROGADDR_RESET(32'h00000000)
) cpu (
    .clk      (clk),
    .resetn   (resetn & ~wdt_reset),
    .mem_valid(mem_valid),
    .mem_instr(mem_instr),
    .mem_ready(mem_ready_sig),
    .mem_addr (mem_addr),
    .mem_wdata(mem_wdata),
    .mem_wstrb(mem_wstrb),
    .mem_rdata(mem_rdata)
);

// =============================================================================
// BRAM — firmware loaded from .mem file
// =============================================================================
reg [31:0] memory [0:1023];
initial begin
    $readmemh("firmware.mem", memory);
  //$readmemh("G://Python//picouC_ATtiny204//picouC_ATtiny204//picouC_ATtiny204.srcs//sim_1//new//firmware.mem",memory);
end

// =============================================================================
// PERIPHERALS
// =============================================================================

// --- Boot LED ---
reg led_boot_reg;
assign led_boot = led_boot_reg;

// --- Timer ---
reg [31:0] hw_timer;
always @(posedge clk or negedge resetn) begin
    if (!resetn) hw_timer <= 0;
    else         hw_timer <= hw_timer + 1;
end

// --- Watchdog ---
always @(posedge clk or negedge resetn) begin
    if (!resetn) begin
        wdt_counter <= 0;
        wdt_reset   <= 0;
    end else begin
        if (wdt_counter > 32'h05F5E100)
            wdt_reset <= 1;
        else
            wdt_counter <= wdt_counter + 1;
        if (mem_valid && |mem_wstrb && mem_addr == 32'h10000030)
            wdt_counter <= 0;
    end
end

// --- PORTMUX.CTRLB ---
// bit0: USART route (0=PA6/PA7, 1=PA1/PA2)
// bit1: SPI   route (0=PA0/PA1/PA2/PA3, 1=PA0/PA3/PA6/PA7)
reg [1:0] portmux;

// --- PORTA registers ---
reg [5:0] porta_dir;  // 1=output
reg [5:0] porta_out;  // driven value when DIR=1

// Synchronise physical pins (avoid metastability)
// Reset to 1 (pullup default) so uart_rx_wire starts idle-HIGH, not X
reg [5:0] pa_sync1, pa_sync2;
always @(posedge clk or negedge resetn) begin
    if (!resetn) begin
        pa_sync1 <= 6'h3F;
        pa_sync2 <= 6'h3F;
    end else begin
        pa_sync1 <= pa;
        pa_sync2 <= pa_sync1;
    end
end

// --- USART ---
reg  [7:0] uart_din;
reg        uart_valid;
wire       uart_tx_ready;
wire [7:0] uart_rx_data;
wire       uart_rx_valid;
reg        uart_read_rx;
wire       uart_tx_wire;
wire       uart_rx_wire;

simple_uart #(.CLK_FREQ(100_000_000), .BAUD(9600)) usart0 (
    .clk     (clk),
    .resetn  (resetn),
    .data_in (uart_din),
    .valid   (uart_valid),
    .ready   (uart_tx_ready),
    .tx      (uart_tx_wire),
    .rx      (uart_rx_wire),
    .data_out(uart_rx_data),
    .rx_valid(uart_rx_valid),
    .read_rx (uart_read_rx)
);

// USB-UART bridge TX always mirrors the USART TX
assign uart_tx_pin = uart_tx_wire;

// --- SPI Master ---
reg  [7:0] spi_din;
reg        spi_wr;
wire [7:0] spi_dout;
wire       spi_ready;
wire       spi_mosi_wire;
wire       spi_sck_wire;
wire       spi_cs_wire;
reg        spi_miso_wire;

spi_master spi_inst (
    .clk    (clk),
    .resetn (resetn),
    .din    (spi_din),
    .wr_en  (spi_wr),
    .dout   (spi_dout),
    .ready  (spi_ready),
    .mosi   (spi_mosi_wire),
    .miso   (spi_miso_wire),
    .sck    (spi_sck_wire),
    .cs     (spi_cs_wire)
);

// --- TWI / I2C Master ---
reg  [7:0] i2c_din;
reg        i2c_wr;
reg        i2c_start;
reg        i2c_stop;
wire       i2c_ready;
wire       i2c_sda_out_wire;
wire       i2c_sda_oe_wire;
wire       i2c_scl_wire;

i2c_master i2c_inst (
    .clk       (clk),
    .resetn    (resetn),
    .din       (i2c_din),
    .wr_en     (i2c_wr),
    .start_cond(i2c_start),
    .stop_cond (i2c_stop),
    .ready     (i2c_ready),
    .sda_out   (i2c_sda_out_wire),
    .sda_oe    (i2c_sda_oe_wire),
    .scl       (i2c_scl_wire)
);

// =============================================================================
// PORTMUX — per-pin drive and OE logic
// =============================================================================
// pa[0]=PA0  pa[1]=PA1  pa[2]=PA2  pa[3]=PA3  pa[4]=PA6  pa[5]=PA7

wire usart_alt = portmux[0];
wire spi_alt   = portmux[1];

reg [5:0] pin_drive;
reg [5:0] pin_oe;

always @(*) begin
    // Default: GPIO (porta registers are reset-initialised so no X)
    pin_drive = porta_out;
    pin_oe    = porta_dir;

    // ---- USART0 ----
    if (!usart_alt) begin
        pin_drive[4] = uart_tx_wire;  // PA6 = TX
        pin_oe   [4] = 1'b1;
        pin_oe   [5] = 1'b0;          // PA7 = RX input
    end else begin
        pin_drive[1] = uart_tx_wire;  // PA1 = TX (alt)
        pin_oe   [1] = 1'b1;
        pin_oe   [2] = 1'b0;          // PA2 = RX input (alt)
    end

    // ---- SPI0 ----
    // CS: always PA0
    pin_drive[0] = spi_cs_wire;
    pin_oe   [0] = 1'b1;

    if (!spi_alt) begin
        pin_drive[1] = spi_mosi_wire; // PA1 = MOSI
        pin_oe   [1] = 1'b1;
        pin_oe   [2] = 1'b0;          // PA2 = MISO input
    end else begin
        pin_drive[4] = spi_mosi_wire; // PA6 = MOSI (alt)
        pin_oe   [4] = 1'b1;
        pin_oe   [5] = 1'b0;          // PA7 = MISO input (alt)
    end

    // ---- PA3: SPI_SCK / TWI_SCL (shared pin, mutually exclusive) ----
    // When SPI CS is LOW (transfer active) → PA3 = SCK
    // When SPI CS is HIGH (SPI idle)       → PA3 = SCL
    // This matches real ATtiny204 behaviour (only one peripheral active at a time)
    pin_oe   [3] = 1'b1;
    if (!spi_cs_wire) // SPI transfer in progress
        pin_drive[3] = spi_sck_wire;
    else              // SPI idle → TWI owns PA3
        pin_drive[3] = i2c_scl_wire;

    // ---- TWI SDA — PA2 (open-drain, pullup on board) ----
    if (i2c_sda_oe_wire) begin
        pin_drive[2] = i2c_sda_out_wire;
        pin_oe   [2] = 1'b1;
    end
    // else SDA is hi-Z (external pullup holds it HIGH)
end

// MISO capture
always @(*) begin
    spi_miso_wire = (!spi_alt) ? pa_sync2[2] : pa_sync2[5];
end

// UART RX — combine Pmod RX and USB-UART bridge RX with AND (wired-AND)
assign uart_rx_wire = ((!usart_alt) ? pa_sync2[5] : pa_sync2[2]) & uart_rx_pin;

// Tristate drivers for each PA pin
assign pa[0] = pin_oe[0] ? pin_drive[0] : 1'bz;
assign pa[1] = pin_oe[1] ? pin_drive[1] : 1'bz;
assign pa[2] = pin_oe[2] ? pin_drive[2] : 1'bz;
assign pa[3] = pin_oe[3] ? pin_drive[3] : 1'bz;
assign pa[4] = pin_oe[4] ? pin_drive[4] : 1'bz;
assign pa[5] = pin_oe[5] ? pin_drive[5] : 1'bz;

// =============================================================================
// MEMORY MAP — READ
// =============================================================================
reg [31:0] rdata;
assign mem_rdata   = rdata;
assign mem_ready_sig = 1'b1;

always @(*) begin
    rdata = 32'h0;
    if (mem_addr < 32'h00001000)
        rdata = memory[mem_addr[11:2]];
    else if (mem_addr == 32'h10000000) rdata = {26'b0, porta_out};
    else if (mem_addr == 32'h10000004) rdata = {26'b0, porta_dir};
    else if (mem_addr == 32'h10000008) rdata = {26'b0, pa_sync2};
    else if (mem_addr == 32'h10000010) rdata = {30'b0, portmux};
    else if (mem_addr == 32'h10000020) rdata = hw_timer;
    else if (mem_addr == 32'h10000040) rdata = {15'b0, uart_rx_valid, 7'b0, uart_tx_ready, uart_rx_data};
    else if (mem_addr == 32'h10000050) rdata = {23'b0, spi_ready, spi_dout};
    else if (mem_addr == 32'h10000060) rdata = {31'b0, i2c_ready};
    else if (mem_addr == 32'h10000074) rdata = {30'b0, sw_gpio};
end

// =============================================================================
// MEMORY MAP — WRITE
// =============================================================================
always @(posedge clk or negedge resetn) begin
    if (!resetn) begin
        // Initialise all peripheral control registers to 0 on reset
        // Prevents X propagation to PA pins before firmware writes
        portmux      <= 2'b00;  // default routing
        porta_dir    <= 6'b0;   // all inputs
        porta_out    <= 6'b0;   // all low
        led_boot_reg <= 1'b0;
        uart_valid   <= 1'b0;
        uart_din     <= 8'b0;
        uart_read_rx <= 1'b0;
        spi_din      <= 8'b0;
        spi_wr       <= 1'b0;
        i2c_din      <= 8'b0;
        i2c_wr       <= 1'b0;
        i2c_start    <= 1'b0;
        i2c_stop     <= 1'b0;
    end else begin
        uart_valid   <= 0;
        uart_read_rx <= 0;
        spi_wr       <= 0;
        i2c_wr       <= 0;
        i2c_start    <= 0;
        i2c_stop     <= 0;

        if (mem_valid && |mem_wstrb) begin
            if (mem_addr < 32'h00001000)
                memory[mem_addr[11:2]] <= mem_wdata;
            else if (mem_addr == 32'h10000000) porta_out <= mem_wdata[5:0];
            else if (mem_addr == 32'h10000004) porta_dir <= mem_wdata[5:0];
            else if (mem_addr == 32'h10000010) portmux   <= mem_wdata[1:0];
            else if (mem_addr == 32'h10000040) begin
                uart_din   <= mem_wdata[7:0];
                uart_valid <= 1;
            end
            else if (mem_addr == 32'h10000050) begin
                spi_din <= mem_wdata[7:0];
                spi_wr  <= 1;
            end
            else if (mem_addr == 32'h10000060) begin
                i2c_din <= mem_wdata[7:0];
                i2c_wr  <= 1;
            end
            else if (mem_addr == 32'h10000064) i2c_start  <= mem_wdata[0];
            else if (mem_addr == 32'h10000068) i2c_stop   <= mem_wdata[0];
            else if (mem_addr == 32'h10000070) led_boot_reg <= mem_wdata[0];
        end

        // Side-effect read: clear uart_rx_valid
        if (mem_valid && !(|mem_wstrb) && mem_addr == 32'h10000040)
            uart_read_rx <= 1;
    end
end

endmodule
