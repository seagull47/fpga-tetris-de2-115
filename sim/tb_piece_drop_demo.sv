`timescale 1ns/1ps
`default_nettype none

module tb_piece_drop_demo;
    reg clk = 0;
    reg rst = 1;
    reg fall_tick = 0;
    wire signed [5:0] piece_x, piece_y;
    wire [15:0] piece_mask;
    wire landed;
    integer row;

    piece_drop_demo dut (
        .clk(clk), .rst(rst), .fall_tick(fall_tick),
        .move_left(1'b0), .move_right(1'b0),
        .piece_x(piece_x), .piece_y(piece_y),
        .piece_mask(piece_mask), .landed(landed)
    );

    always #5 clk = ~clk;

    task check_state(input logic signed [5:0] expected_y, input logic expected_landed);
        begin
            if (piece_x !== 6'sd4 || piece_y !== expected_y
                || piece_mask !== 16'h0033 || landed !== expected_landed)
                $fatal(1, "FAIL at %0t: expected x=4 y=%0d mask=0033 landed=%b, got x=%0d y=%0d mask=%h landed=%b",
                       $time, expected_y, expected_landed, piece_x, piece_y, piece_mask, landed);
        end
    endtask

    // Drive at a falling edge and check at the next falling edge.
    task step(input logic reset, input logic tick,
              input logic signed [5:0] expected_y, input logic expected_landed);
        begin
            rst = reset;
            fall_tick = tick;
            @(negedge clk);
            check_state(expected_y, expected_landed);
        end
    endtask

    initial begin
        if ($test$plusargs("vcd")) begin
            $dumpfile("piece_drop_demo.vcd");
            $dumpvars(0, tb_piece_drop_demo.dut);
        end

        @(negedge clk);
        check_state(0, 0);
        step(0, 0, 0, 0);

        // The enable changes while clk is low. Position must wait for posedge.
        fall_tick = 1;
        #1;
        check_state(0, 0);
        @(negedge clk);
        check_state(1, 0);
        step(0, 0, 1, 0);

        for (row = 2; row <= 18; row = row + 1) begin
            step(0, 1, row[5:0], row == 18);
            step(0, 0, row[5:0], row == 18);
        end

        repeat (3) begin
            step(0, 1, 18, 1);
            step(0, 0, 18, 1);
        end

        // Reset takes priority over a simultaneous tick and allows a new drop.
        step(1, 1, 0, 0);
        step(0, 0, 0, 0);
        step(0, 1, 1, 0);
        step(0, 0, 1, 0);

        $display("PASS tb_piece_drop_demo: reset, clock enable, 18 steps, idle hold, landed hold, reset priority and restart");
        $finish;
    end

    initial begin
        #1000;
        $fatal(1, "FAIL tb_piece_drop_demo: simulation timeout");
    end
endmodule

`default_nettype wire
