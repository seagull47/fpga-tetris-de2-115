`timescale 1ns/1ps
`default_nettype none

// At 25.175 MHz the default cadence is one event every half second.
module drop_tick #(
    parameter integer FALL_CYCLES = 12587500
) (
    input wire clk, rst,
    output reg fall_tick
);
    function integer count_width;
        input integer period;
        integer remaining;
        begin
            count_width = 1;
            remaining = period - 1;
            while (remaining > 1) begin
                count_width = count_width + 1;
                remaining = remaining >> 1;
            end
        end
    endfunction
    localparam WIDTH = count_width(FALL_CYCLES);
    localparam [WIDTH-1:0] LAST = FALL_CYCLES - 1;
    reg [WIDTH-1:0] count;

    always @(posedge clk) begin
        if (rst) begin
            count <= 0;
            fall_tick <= 0;
        end else if (count == LAST) begin
            count <= 0;
            fall_tick <= 1;
        end else begin
            count <= count + 1'b1;
            fall_tick <= 0;
        end
    end
endmodule

`default_nettype wire
