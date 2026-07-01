module i2c_master (
    input clk,
    input resetn,
    
    // CPU Interface
    input [7:0] din,
    input wr_en,
    input start_cond,
    input stop_cond,
    output reg ready,
    
    // I2C Interface
    output sda_out,
    output reg sda_oe,
    output reg scl
);

    // Simplified I2C Master State Machine (for demonstration)
    reg [3:0] state;
    reg [2:0] bit_cnt;
    reg [7:0] shift_reg;
    reg [7:0] clk_div;
    
    reg sda_out_reg;
    assign sda_out = sda_out_reg;
    
    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            state <= 0;
            ready <= 1;
            scl <= 1;
            sda_oe <= 0;
            sda_out_reg <= 0;
        end else begin
            case (state)
                0: begin // IDLE
                    scl <= 1;
                    sda_oe <= 0; // release SDA
                    if (start_cond && ready) begin
                        state <= 1; // Send START
                        ready <= 0;
                        clk_div <= 0;
                    end else if (wr_en && ready) begin
                        shift_reg <= din;
                        bit_cnt <= 7;
                        ready <= 0;
                        state <= 3; // Send Byte
                    end else if (stop_cond && ready) begin
                        state <= 6; // Send STOP
                        ready <= 0;
                    end
                end
                
                1: begin // START
                    sda_oe <= 1;
                    sda_out_reg <= 0;
                    clk_div <= clk_div + 1;
                    if (clk_div == 8'd20) begin
                        scl <= 0;
                        state <= 0;
                        ready <= 1;
                    end
                end
                
                3: begin // Shift Bit Out
                    sda_oe <= 1;
                    sda_out_reg <= shift_reg[7];
                    clk_div <= clk_div + 1;
                    if (clk_div == 8'd10) begin
                        scl <= 1;
                        state <= 4;
                        clk_div <= 0;
                    end
                end
                
                4: begin // Hold SCL High
                    clk_div <= clk_div + 1;
                    if (clk_div == 8'd10) begin
                        scl <= 0;
                        state <= 5;
                        clk_div <= 0;
                    end
                end
                
                5: begin // Next Bit or ACK
                    if (bit_cnt == 0) begin
                        state <= 0;
                        ready <= 1;
                    end else begin
                        bit_cnt <= bit_cnt - 1;
                        shift_reg <= {shift_reg[6:0], 1'b0};
                        state <= 3;
                    end
                end
                
                6: begin // STOP
                    scl <= 1;
                    clk_div <= clk_div + 1;
                    if (clk_div == 8'd20) begin
                        sda_oe <= 0; // Release SDA -> goes high while SCL high -> STOP
                        ready <= 1;
                        state <= 0;
                    end
                end
            endcase
        end
    end

endmodule
