`timescale 1ns/1ps
`default_nettype none

// Bit 4*y+x represents local cell (x,y), with the anchor at (0,0).
// Rotation counts clockwise quarter-turns about a fixed local center.
module piece_rom (
    input wire [2:0] piece_type, // 1..7: I, O, T, S, Z, J, L. 0 is invalid.
    input wire [1:0] rotation,
    output reg [15:0] piece_mask
);
    always @* begin
        case ({piece_type, rotation})
            // I rotates about (1.5,1.5) in the full 4x4 grid.
            5'b001_00: piece_mask = 16'h00F0;
            5'b001_01: piece_mask = 16'h4444;
            5'b001_10: piece_mask = 16'h0F00;
            5'b001_11: piece_mask = 16'h2222;

            // O rotates about (0.5,0.5) and occupies the same cells.
            5'b010_00, 5'b010_01, 5'b010_10, 5'b010_11:
                piece_mask = 16'h0033;

            // T, S, Z, J, L rotate about (1,1) in the top-left 3x3.
            5'b011_00: piece_mask = 16'h0072;
            5'b011_01: piece_mask = 16'h0262;
            5'b011_10: piece_mask = 16'h0270;
            5'b011_11: piece_mask = 16'h0232;

            5'b100_00: piece_mask = 16'h0036;
            5'b100_01: piece_mask = 16'h0462;
            5'b100_10: piece_mask = 16'h0360;
            5'b100_11: piece_mask = 16'h0231;

            5'b101_00: piece_mask = 16'h0063;
            5'b101_01: piece_mask = 16'h0264;
            5'b101_10: piece_mask = 16'h0630;
            5'b101_11: piece_mask = 16'h0132;

            5'b110_00: piece_mask = 16'h0071;
            5'b110_01: piece_mask = 16'h0226;
            5'b110_10: piece_mask = 16'h0470;
            5'b110_11: piece_mask = 16'h0322;

            5'b111_00: piece_mask = 16'h0074;
            5'b111_01: piece_mask = 16'h0622;
            5'b111_10: piece_mask = 16'h0170;
            5'b111_11: piece_mask = 16'h0223;

            default: piece_mask = 16'h0000;
        endcase
    end
endmodule

`default_nettype wire
