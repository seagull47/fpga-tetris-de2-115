`timescale 1ns/1ps
`default_nettype none

// A single 2x2 O piece, with coordinates measured in board cells.
module piece_drop_demo (
    input wire clk,
    input wire rst,              // Synchronous, active high.
    input wire fall_tick,        // One-cycle clock enable.
    input wire move_left,        // One-cycle move event.
    input wire move_right,       // One-cycle move event.
    output reg signed [5:0] piece_x,
    output reg signed [5:0] piece_y,
    output wire [15:0] piece_mask,
    output wire landed
);
    localparam signed [5:0] MIN_X = 6'sd0;
    localparam signed [5:0] MAX_X = 6'sd8;  // Rightmost occupied column is x + 1.
    localparam signed [5:0] LAST_Y = 6'sd18; // Last occupied row is y + 1.

    assign piece_mask = 16'h0033; // Bits 0, 1, 4, 5 in the 4x4 row-major mask.
    assign landed = (piece_y == LAST_Y);

    always @(posedge clk) begin
        if (rst) begin
            piece_x <= 6'sd4;
            piece_y <= 6'sd0;
        end else if (!landed) begin
            // Both axes may update on the same clock edge.
            if (fall_tick)
                piece_y <= piece_y + 6'sd1;

            if (move_left && !move_right && piece_x > MIN_X)
                piece_x <= piece_x - 6'sd1;
            else if (move_right && !move_left && piece_x < MAX_X)
                piece_x <= piece_x + 6'sd1;
        end
    end
endmodule

`default_nettype wire
