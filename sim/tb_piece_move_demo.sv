`timescale 1ns/1ps
`default_nettype none

module tb_piece_move_demo;
    localparam [3:0] IDLE = 4'b0000, RESET = 4'b1000, LEFT = 4'b0100,
                     RIGHT = 4'b0010, FALL = 4'b0001;

    reg clk = 0;
    reg rst = 1;
    reg move_left = 0;
    reg move_right = 0;
    reg fall_tick = 0;
    wire signed [5:0] piece_x, piece_y;
    wire [15:0] piece_mask;
    wire landed;
    integer col, row;

    piece_drop_demo dut (
        .clk(clk), .rst(rst), .fall_tick(fall_tick),
        .move_left(move_left), .move_right(move_right),
        .piece_x(piece_x), .piece_y(piece_y),
        .piece_mask(piece_mask), .landed(landed)
    );

    always #5 clk = ~clk;

    task check_state(input logic signed [5:0] expected_x, expected_y,
                     input logic expected_landed);
        if (piece_x !== expected_x || piece_y !== expected_y
            || landed !== expected_landed || piece_mask !== 16'h0033)
            $fatal(1, "FAIL at %0t: expected (%0d,%0d) landed=%b mask=0033, got (%0d,%0d) landed=%b mask=%h",
                   $time, expected_x, expected_y, expected_landed,
                   piece_x, piece_y, landed, piece_mask);
    endtask

    // Drive during clk low, then sample after one rising edge.
    task step(input logic [3:0] events,
              input logic signed [5:0] expected_x, expected_y,
              input logic expected_landed);
        begin
            {rst, move_left, move_right, fall_tick} = events;
            @(negedge clk);
            check_state(expected_x, expected_y, expected_landed);
        end
    endtask

    initial begin
        if ($test$plusargs("vcd")) begin
            $dumpfile("piece_move_demo.vcd");
            $dumpvars(0, tb_piece_move_demo.dut);
        end

        @(negedge clk);
        check_state(4, 0, 0);
        step(IDLE, 4, 0, 0);

        move_left = 1;
        #1;
        check_state(4, 0, 0); // An event alone must not clock the piece.
        @(negedge clk);
        check_state(3, 0, 0);
        step(IDLE, 3, 0, 0);
        step(LEFT | RIGHT, 3, 0, 0);
        for (col = 2; col >= 0; col = col - 1) begin
            step(LEFT, col[5:0], 0, 0);
            step(IDLE, col[5:0], 0, 0);
        end
        step(LEFT, 0, 0, 0);
        step(LEFT | RIGHT, 0, 0, 0);

        for (col = 1; col <= 8; col = col + 1) begin
            step(RIGHT, col[5:0], 0, 0);
            step(IDLE, col[5:0], 0, 0);
        end
        step(RIGHT, 8, 0, 0);
        step(LEFT | RIGHT, 8, 0, 0);
        step(RIGHT | FALL, 8, 1, 0);
        step(LEFT | FALL, 7, 2, 0);
        step(RIGHT | FALL, 8, 3, 0);
        step(LEFT | RIGHT | FALL, 8, 4, 0);
        step(RESET | LEFT | FALL, 4, 0, 0); // Reset takes priority in midair.
        step(IDLE, 4, 0, 0);

        for (row = 1; row <= 17; row = row + 1) begin
            step(FALL, 4, row[5:0], 0);
            step(IDLE, 4, row[5:0], 0);
        end
        step(RIGHT | FALL, 5, 18, 1); // Both axes update on the landing edge.
        step(LEFT, 5, 18, 1);
        step(RIGHT | FALL, 5, 18, 1);
        step(IDLE, 5, 18, 1);
        step(RESET | RIGHT | FALL, 4, 0, 0);
        step(LEFT, 3, 0, 0);

        $display("PASS tb_piece_move_demo: reset, left/right, both bounds, idle, simultaneous events, landed hold");
        $finish;
    end

    initial begin
        #2000;
        $fatal(1, "FAIL tb_piece_move_demo: simulation timeout");
    end
endmodule

`default_nettype wire
