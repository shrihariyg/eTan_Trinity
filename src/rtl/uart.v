module simple_uart(
    input clk,
    input resetn,

    // TX
    input [7:0] data_in,
    input valid,
    output reg ready,
    output reg tx,
    
    // RX
    input rx,
    output reg [7:0] data_out,
    output reg rx_valid,
    input read_rx
);

parameter CLK_FREQ = 100_000_000;
parameter BAUD = 115200;
localparam DIV = CLK_FREQ / BAUD;
localparam HALF_DIV = DIV / 2;

// ================= TX LOGIC =================
reg [31:0] tx_counter = 0;
reg [9:0] tx_shift_reg = 10'b1111111111;
reg [3:0] tx_bit_index = 0;
reg tx_busy = 0;

always @(posedge clk) begin
    if (!resetn) begin
        tx <= 1;
        ready <= 1;
        tx_busy <= 0;
        tx_counter <= 0;
        tx_bit_index <= 0;
    end else begin
        // Start transmission
        if (valid && ready) begin
            // start(0) + data + stop(1)
            tx_shift_reg <= {1'b1, data_in, 1'b0};
            tx_busy <= 1;
            ready <= 0;
            tx_counter <= 0;
            tx_bit_index <= 0;
        end

        // Sending bits
        if (tx_busy) begin
            if (tx_counter == DIV-1) begin
                tx_counter <= 0;

                tx <= tx_shift_reg[0];
                tx_shift_reg <= {1'b1, tx_shift_reg[9:1]};
                tx_bit_index <= tx_bit_index + 1;

                if (tx_bit_index == 9) begin
                    tx_busy <= 0;
                    ready <= 1;
                    tx <= 1;
                end
            end else begin
                tx_counter <= tx_counter + 1;
            end
        end
    end
end

// ================= RX LOGIC =================
reg [31:0] rx_counter = 0;
reg [7:0] rx_shift_reg = 0;
reg [3:0] rx_bit_index = 0;
reg [1:0] rx_state = 0; // 0: IDLE, 1: START, 2: DATA, 3: STOP

// Synchronize rx to avoid metastability
reg rx_sync1 = 1, rx_sync2 = 1;
always @(posedge clk) begin
    rx_sync1 <= rx;
    rx_sync2 <= rx_sync1;
end

always @(posedge clk) begin
    if (!resetn) begin
        data_out <= 0;
        rx_valid <= 0;
        rx_state <= 0;
        rx_counter <= 0;
        rx_bit_index <= 0;
    end else begin
        if (read_rx) begin
            rx_valid <= 0; // Clear valid flag when read
        end
        
        case (rx_state)
            0: begin // IDLE
                if (rx_sync2 == 0) begin // Start bit detected
                    rx_state <= 1;
                    rx_counter <= 0;
                end
            end
            1: begin // START
                if (rx_counter == HALF_DIV-1) begin
                    if (rx_sync2 == 0) begin // Confirm start bit
                        rx_state <= 2;
                        rx_counter <= 0;
                        rx_bit_index <= 0;
                    end else begin
                        rx_state <= 0; // Glitch
                    end
                end else begin
                    rx_counter <= rx_counter + 1;
                end
            end
            2: begin // DATA
                if (rx_counter == DIV-1) begin
                    rx_counter <= 0;
                    rx_shift_reg <= {rx_sync2, rx_shift_reg[7:1]};
                    rx_bit_index <= rx_bit_index + 1;
                    if (rx_bit_index == 7) begin
                        rx_state <= 3;
                    end
                end else begin
                    rx_counter <= rx_counter + 1;
                end
            end
            3: begin // STOP
                if (rx_counter == DIV-1) begin
                    rx_counter <= 0;
                    rx_state <= 0;
                    data_out <= rx_shift_reg;
                    rx_valid <= 1; // Set valid flag
                end else begin
                    rx_counter <= rx_counter + 1;
                end
            end
        endcase
    end
end

endmodule