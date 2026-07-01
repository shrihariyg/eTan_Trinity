`timescale 1ns / 1ps
`default_nettype none
// =============================================================================
// Testbench for picouC ATtiny204 - Phase 1 (PORT Controller + PORTMUX)
// Set file type to SystemVerilog in Vivado (required for automatic, join_any)
// =============================================================================

module tb_top;

    // ---- DUT Signals ----
    reg        clk;
    reg        resetn;
    reg  [1:0] sw_gpio;
    wire       led_boot;
    wire       uart_tx_pin;
    reg        uart_rx_pin;

    // ATtiny204 PA Pmod pins (bidirectional)
    wire [5:0] pa;

    // Pull-ups for TWI (PA2=SDA, PA3=SCL) - open-drain lines
    pullup (pa[2]);
    pullup (pa[3]);

    // ---- Instantiate DUT ----
    top uut (
        .clk         (clk),
        .resetn      (resetn),
        .sw_gpio     (sw_gpio),
        .led_boot    (led_boot),
        .pa          (pa),
        .uart_tx_pin (uart_tx_pin),
        .uart_rx_pin (uart_rx_pin)
    );

    // ---- Clock: 100MHz ----
    initial clk = 0;
    always  #5 clk = ~clk; // 10ns period

    // Display $time in nanoseconds (not ps) — matches timescale 1ns/1ps
    initial $timeformat(-9, 0, " ns", 12);

    // ---- UART 9600 baud parameters ----
    localparam integer BAUD_RATE  = 9600;
    localparam integer BIT_PERIOD = 1_000_000_000 / BAUD_RATE; // 104166 ns

    // ----------------------------------------------------------------
    // Task: Receive one byte from uart_tx_pin
    // KEY FIX: waits for line to be idle (HIGH) before detecting start
    //          bit. This prevents false triggers on data-bit negedges.
    // ----------------------------------------------------------------
    task automatic uart_rx_capture(output reg [7:0] data);
        integer i;
        begin
            // Step 1: Ensure line is idle (HIGH) before watching for start bit
            // If we're called while the line is already low (mid-byte),
            // wait for a posedge (stop bit or inter-byte idle) first.
            if (uart_tx_pin !== 1'b1)
                @(posedge uart_tx_pin);

            // Step 2: Now wait for the real start bit (HIGH -> LOW)
            @(negedge uart_tx_pin);

            // Step 3: Sample at mid-bit to confirm it is a real start bit
            #(BIT_PERIOD / 2);
            if (uart_tx_pin !== 1'b0) begin
                $display("%0t WARNING: False start bit on uart_tx_pin, skipping.", $time);
                data = 8'hXX;
            end else begin
                // Step 4: Sample 8 data bits (LSB first) at mid-bit
                for (i = 0; i < 8; i = i + 1) begin
                    #BIT_PERIOD;
                    data[i] = uart_tx_pin;
                end
                #BIT_PERIOD; // consume stop bit
                $display("%0t UART TX: 0x%02X ('%c')", $time, data,
                         (data >= 32 && data <= 126) ? data : 8'h3F);
            end
        end
    endtask

    // ----------------------------------------------------------------
    // Task: Inject one byte into DUT via uart_rx_pin
    // ----------------------------------------------------------------
    reg pa5_drive_en;
    reg pa5_drive_val;
    // Conditional driver: only drives when pa5_drive_en is high
    assign (pull1, pull0) pa[5] = pa5_drive_en ? pa5_drive_val : 1'bz;

    task automatic uart_inject(input [7:0] data);
        integer i;
        begin
            $display("%0t Injecting 0x%02X ('%c') into PA7 (UART RX)", $time, data,
                     (data >= 32 && data <= 126) ? data : 8'h3F);
            pa5_drive_en  = 1;
            pa5_drive_val = 1'b0; // start bit
            #BIT_PERIOD;
            for (i = 0; i < 8; i = i + 1) begin
                pa5_drive_val = data[i];
                #BIT_PERIOD;
            end
            pa5_drive_val = 1'b1; // stop bit
            #BIT_PERIOD;
            pa5_drive_en  = 0;   // release
        end
    endtask

    // ----------------------------------------------------------------
    // Task: Monitor TWI START condition on PA2(SDA)/PA3(SCL)
    // ----------------------------------------------------------------
    task automatic twi_monitor_start();
        begin
            // Watch for SDA falling edge while SCL is high
            forever begin
                @(negedge pa[2]);  // SDA fell
                if (pa[3] === 1'b1) begin
                    $display("%0t TWI: START condition detected (SDA low while SCL high)", $time);
                    break;
                end
            end
        end
    endtask

    // ----------------------------------------------------------------
    // Task: Wait for UART TX to be TRULY idle.
    // Strategy: loop until uart_tx_pin stays HIGH for 30 consecutive
    // bit-periods (~3.1ms). A single @(posedge) only catches a stop bit
    // inside a message - this catches the real end-of-transmission.
    // ----------------------------------------------------------------
    task automatic wait_tx_idle();
        reg busy;
        begin
            busy = 1;
            while (busy) begin
                // Step 1: get to a HIGH state
                if (uart_tx_pin !== 1'b1)
                    @(posedge uart_tx_pin);
                // Step 2: check it stays HIGH for 30 bit-periods
                fork
                    begin : stay_high
                        #(BIT_PERIOD * 30); // ~3.1ms sustained idle
                        busy = 0;           // success - truly idle
                        disable went_low;
                    end
                    begin : went_low
                        @(negedge uart_tx_pin); // another char started - not idle yet
                        disable stay_high;
                    end
                join
            end
            $display("%0t UART TX truly idle (sustained HIGH > 3ms)", $time);
        end
    endtask

    // ---- Captured byte output variable ----
    reg [7:0] rx_byte;
    reg [7:0] spi_capture;

    // ---- Main Test Sequence ----
    initial begin
        $display("====================================================");
        $display("  picouC ATtiny204 - Phase 1 Testbench              ");
        $display("====================================================");

        // Initialise all inputs
        resetn        = 0;
        sw_gpio       = 2'b10;
        uart_rx_pin   = 1'b1;
        pa5_drive_en  = 0;
        pa5_drive_val = 1'b1;

        // Hold reset for 1us
        #1000;
        resetn = 1;
        $display("%0t RESET released - CPU booting...", $time);

        // TEST 1: Boot LED
        $display("%0t TEST 1: Checking Boot LED (LD0)...", $time);
        begin : boot_led_test
            reg done;
            done = 0;
            fork
                begin
                    wait (led_boot === 1'b1);
                    $display("%0t PASS: Boot LED ON.", $time);
                    done = 1;
                end
                begin
                    #10_000_000;
                    if (!done)
                        $display("%0t FAIL: Boot LED not ON after 10ms.", $time);
                end
            join_any
            disable fork;
        end

        // ============================================================
        // TEST 2: UART TX Boot Banner
        //   Banner starts ~1ms after reset (right after LED_BOOT).
        //   Capture first char to confirm TX is active, then 4 more.
        // ============================================================
        $display("%0t TEST 2: Waiting for UART TX (uart_tx_pin / PA6)...", $time);
        uart_rx_capture(rx_byte);
        $display("%0t PASS: UART TX active. First banner byte = 0x%02X ('%c')",
                 $time, rx_byte, (rx_byte >= 32 && rx_byte <= 126) ? rx_byte : 8'h3F);
        repeat (4) uart_rx_capture(rx_byte);

        // ============================================================
        // TEST 3: SPI Transaction on PA0(CS) / PA1(MOSI) / PA3(SCK)
        //   Firmware prints "SPI TX: 0xAB -> MISO: " then calls
        //   spi_transfer(0xAB). CS fires at ~292ms after reset.
        //   Timeout: 500ms (generous — SPI fires at ~287ms from here).
        // ============================================================
        $display("%0t TEST 3: Waiting for SPI CS (PA0) to go LOW...", $time);
        begin : spi_wait
            reg spi_done;
            spi_done = 0;
            fork
                begin
                    @(negedge pa[0]);
                    $display("%0t SPI: CS (PA0) asserted LOW", $time);
                    begin : spi_bits
                        integer bi;
                        for (bi = 7; bi >= 0; bi = bi - 1) begin
                            @(posedge pa[3]); // sample MOSI on rising SCK
                            spi_capture[bi] = pa[1];
                        end
                    end
                    @(posedge pa[0]);
                    $display("%0t PASS: SPI CS de-asserted. MOSI byte = 0x%02X",
                             $time, spi_capture);
                    spi_done = 1;
                end
                begin
                    #500_000_000; // 500ms timeout
                    if (!spi_done)
                        $display("%0t FAIL: SPI timed out", $time);
                end
            join_any
            disable fork;
        end

        // ============================================================
        // TEST 4: TWI START Condition on PA2(SDA) / PA3(SCL)
        //   Firmware calls twi_write_byte() right after spi_transfer().
        //   START condition fires at ~305ms. No extra timeout needed
        //   since this immediately follows the SPI test.
        // ============================================================
        $display("%0t TEST 4: Waiting for TWI START (SDA=PA2, SCL=PA3)...", $time);
        begin : twi_wait
            reg twi_done;
            twi_done = 0;
            fork
                begin
                    twi_monitor_start();
                    $display("%0t PASS: TWI START condition observed.", $time);
                    twi_done = 1;
                end
                begin
                    #50_000_000; // 50ms timeout after SPI (TWI fires within 15ms of SPI)
                    if (!twi_done)
                        $display("%0t FAIL: TWI START not seen within 50ms of SPI", $time);
                end
            join_any
            disable fork;
        end

        // ============================================================
        // TEST 5: UART RX Echo
        //
        // FIX A — wait_tx_idle() loops until uart_tx_pin stays HIGH
        //   for 30 full bit-periods (~3.1ms). This guarantees the entire
        //   banner + "TWI: wrote..." string has finished transmitting.
        //   A plain @(posedge) catches ONE stop bit mid-message.
        //
        // FIX B — fork inject + capture simultaneously.
        //   uart_inject drives PA7 for ~1ms (10 bit-periods).
        //   The echo appears on PA6 ~300ns after injection completes.
        //   If inject finishes before capture starts, the echo start
        //   bit is missed. Parallel fork avoids this race entirely.
        // ============================================================
        $display("%0t TEST 5: Waiting for UART TX to go fully idle...", $time);
        wait_tx_idle();
        $display("%0t TEST 5: Injecting 'H' + listening for echo simultaneously...", $time);
        fork
            uart_inject(8'h48);        // drives PA7 (UART RX path)
            uart_rx_capture(rx_byte);  // monitors PA6 (UART TX) for CPU echo
        join
        if (rx_byte === 8'h48)
            $display("%0t PASS: Echo matched! Received 0x%02X = 'H'", $time, rx_byte);
        else
            $display("%0t FAIL: Echo mismatch! Expected 0x48 'H', got 0x%02X '%c'",
                     $time, rx_byte, (rx_byte >= 32 && rx_byte <= 126) ? rx_byte : 8'h3F);

        // Done
        #10_000;
        $display("====================================================");
        $display("  ALL PHASE 1 TESTS COMPLETED                       ");
        $display("====================================================");
        $finish;
    end

    // ---- Timeout safety net ----
    // Timing budget (new firmware order: SPI/TWI before banner):
    //   SPI fires           : ~2µs after reset
    //   TWI fires           : ~5µs after reset
    //   Banner start        : ~10µs
    //   Banner + SPI/TWI prints done: ~340ms (268+57 chars × 1.042ms)
    //   Echo (wait_tx_idle) : ~343ms, echo captured ~344ms
    //   Total needed        : ~350ms  →  600ms gives very comfortable margin
    initial begin
        #600_000_000;  // 600ms
        $display("%0t TIMEOUT: Simulation exceeded 600ms limit.", $time);
        $finish;
    end

endmodule
`default_nettype wire
