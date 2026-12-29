`timescale 1ns/1ps
`default_nettype none

module tb_piece_rom;
    reg [2:0] piece_type;
    reg [1:0] rotation;
    wire [15:0] piece_mask;

    // Reference drawings in reading order, independent of the RTL hex table.
    reg [127:0] expected_cells [1:7][0:3];
    reg [15:0] first_mask, rotated_mask, expected_mask;
    integer type_index, turn, cell_index, occupied, edge_index;

    piece_rom dut (
        .piece_type(piece_type), .rotation(rotation), .piece_mask(piece_mask)
    );

    function automatic [15:0] rotate_clockwise(input [15:0] mask, input integer last_cell);
        integer x, y;
        begin
            rotate_clockwise = 16'h0000;
            for (y = 0; y <= last_cell; y = y + 1)
                for (x = 0; x <= last_cell; x = x + 1)
                    rotate_clockwise[4*x + (last_cell-y)] = mask[4*y+x];
        end
    endfunction

    initial begin
        expected_cells[1][0] = {"....", "####", "....", "...."};
        expected_cells[1][1] = {"..#.", "..#.", "..#.", "..#."};
        expected_cells[1][2] = {"....", "....", "####", "...."};
        expected_cells[1][3] = {".#..", ".#..", ".#..", ".#.."};

        expected_cells[2][0] = {"##..", "##..", "....", "...."};
        expected_cells[2][1] = {"##..", "##..", "....", "...."};
        expected_cells[2][2] = {"##..", "##..", "....", "...."};
        expected_cells[2][3] = {"##..", "##..", "....", "...."};

        expected_cells[3][0] = {".#..", "###.", "....", "...."};
        expected_cells[3][1] = {".#..", ".##.", ".#..", "...."};
        expected_cells[3][2] = {"....", "###.", ".#..", "...."};
        expected_cells[3][3] = {".#..", "##..", ".#..", "...."};

        expected_cells[4][0] = {".##.", "##..", "....", "...."};
        expected_cells[4][1] = {".#..", ".##.", "..#.", "...."};
        expected_cells[4][2] = {"....", ".##.", "##..", "...."};
        expected_cells[4][3] = {"#...", "##..", ".#..", "...."};

        expected_cells[5][0] = {"##..", ".##.", "....", "...."};
        expected_cells[5][1] = {"..#.", ".##.", ".#..", "...."};
        expected_cells[5][2] = {"....", "##..", ".##.", "...."};
        expected_cells[5][3] = {".#..", "##..", "#...", "...."};

        expected_cells[6][0] = {"#...", "###.", "....", "...."};
        expected_cells[6][1] = {".##.", ".#..", ".#..", "...."};
        expected_cells[6][2] = {"....", "###.", "..#.", "...."};
        expected_cells[6][3] = {".#..", ".#..", "##..", "...."};

        expected_cells[7][0] = {"..#.", "###.", "....", "...."};
        expected_cells[7][1] = {".#..", ".#..", ".##.", "...."};
        expected_cells[7][2] = {"....", "###.", "#...", "...."};
        expected_cells[7][3] = {"##..", ".#..", ".#..", "...."};

        for (type_index = 1; type_index <= 7; type_index = type_index + 1) begin
            piece_type = type_index[2:0];
            case (type_index)
                1: edge_index = 3; // Center of a 4x4 grid.
                2: edge_index = 1; // Center of a 2x2 grid.
                default: edge_index = 2;
            endcase

            for (turn = 0; turn < 4; turn = turn + 1) begin
                rotation = turn[1:0];
                #1;
                occupied = 0;
                for (cell_index = 0; cell_index < 16; cell_index = cell_index + 1) begin
                    expected_mask[cell_index] =
                        (expected_cells[type_index][turn][127 - 8*cell_index -: 8] == "#");
                    if (piece_mask[cell_index] === 1'b1)
                        occupied = occupied + 1;
                end

                if (piece_mask !== expected_mask || occupied != 4)
                    $fatal(1, "FAIL type=%0d rotation=%0d: expected %h, got %h (%0d occupied)",
                           piece_type, rotation, expected_mask, piece_mask, occupied);
                if (piece_type == 3'd2 && piece_mask !== 16'h0033)
                    $fatal(1, "FAIL O mask incompatible with A1/A2 at rotation %0d", rotation);

                if (turn == 0)
                    first_mask = piece_mask;
                else if (piece_mask !== rotated_mask)
                    $fatal(1, "FAIL type=%0d rotation=%0d: wrong clockwise rotation",
                           piece_type, rotation);
                rotated_mask = rotate_clockwise(piece_mask, edge_index);
            end

            rotation = rotation + 2'd1;
            #1;
            if (rotation !== 2'd0 || piece_mask !== first_mask || rotated_mask !== first_mask)
                $fatal(1, "FAIL type=%0d: four clockwise turns did not return to start", piece_type);
        end

        piece_type = 3'd0;
        for (turn = 0; turn < 4; turn = turn + 1) begin
            rotation = turn[1:0];
            #1;
            if (piece_mask !== 16'h0000)
                $fatal(1, "FAIL invalid type at rotation %0d: expected 0000, got %h",
                       rotation, piece_mask);
        end

        $display("PASS tb_piece_rom: 28 exact masks, four cells each, seven rotation cycles, invalid type, O compatibility");
        $finish;
    end
endmodule

`default_nettype wire
