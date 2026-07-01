module spi_master (
    input clk,
    input resetn,
    
    // CPU Interface
    input [7:0] din,
    input wr_en,
    output reg [7:0] dout,
    output reg ready,
    
    // SPI Interface
    output reg mosi,
    input miso,
    output reg sck,
    output reg cs
);

    reg [2:0] state;
    reg [2:0] bit_cnt;
    reg [7:0] shift_reg;
    reg [7:0] clk_div;
    
    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            state <= 0;
            ready <= 1;
            sck <= 0;
            cs <= 1;
            mosi <= 0;
        end else begin
            case (state)
                0: begin
                    cs <= 1;
                    sck <= 0;
                    if (wr_en && ready) begin
                        shift_reg <= din;
                        ready <= 0;
                        bit_cnt <= 7;
                        cs <= 0;
                        clk_div <= 0;
                        state <= 1;
                    end
                end
                
                1: begin // Setup data (MOSI)
                    mosi <= shift_reg[7];
                    clk_div <= clk_div + 1;
                    if (clk_div == 8'd10) begin // Delay
                        state <= 2;
                        clk_div <= 0;
                    end
                end
                
                2: begin // Rising edge SCK
                    sck <= 1;
                    clk_div <= clk_div + 1;
                    if (clk_div == 8'd10) begin
                        shift_reg <= {shift_reg[6:0], miso}; // Sample MISO
                        state <= 3;
                        clk_div <= 0;
                    end
                end
                
                3: begin // Falling edge SCK
                    sck <= 0;
                    clk_div <= clk_div + 1;
                    if (clk_div == 8'd10) begin
                        clk_div <= 0;
                        if (bit_cnt == 0) begin
                            dout <= shift_reg;
                            ready <= 1;
                            state <= 0; // Done
                        end else begin
                            bit_cnt <= bit_cnt - 1;
                            state <= 1; // Next bit
                        end
                    end
                end
            endcase
        end
    end

endmodule
