`timescale 1ns / 1ps

module btn_debouncer (
    input  clk,
    input  reset,
    input  i_btn,
    output o_btn
);

    reg [7:0] q_reg;
    reg w_1mhz;
    reg [$clog2(50):0] counter_reg;
    wire debounce;
    reg edge_reg;

    always @(posedge clk, posedge reset) begin
        if (reset) begin
            counter_reg <= 0;
            w_1mhz <= 0;
        end else begin
            counter_reg <= counter_reg + 1;
            if (counter_reg == 50 - 1) begin
                counter_reg <= 0;
                w_1mhz <= ~w_1mhz;
            end
        end
    end

    always @(posedge w_1mhz, posedge reset) begin
        if (reset) begin
            q_reg[7:0] <= 8'h00;
        end else begin
            q_reg <= {i_btn, q_reg[7:1]};

        end
    end

    assign debounce = &q_reg;

    always @(posedge clk, posedge reset) begin
        if (reset) begin
            edge_reg <= 1'b0;
        end else begin
            edge_reg <= debounce;
        end
    end

    assign o_btn = debounce & ~edge_reg;

endmodule
