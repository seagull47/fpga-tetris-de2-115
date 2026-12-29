`timescale 1ns/1ps
module tb_tetris_board;
    reg clk=0, rst=1, lock_start=0, read_en=0;
    reg signed [5:0] lock_x,lock_y;
    reg [15:0] lock_mask;
    reg [2:0] lock_type;
    reg [4:0] read_row;
    wire [39:0] read_data;
    wire busy,lock_done;
    wire clear_start=1'b0;
    wire clear_done;
    wire [4:0] cleared_count;
    integer row, locks=0;
    tetris_board dut (.*);
    always #5 clk=~clk;
    always @(posedge clk) if (dut.state == dut.WRITE_CELL) begin
        if ((dut.cell_in_bounds && dut.row_address < 20) !== 1'b1)
            $fatal(1,"invalid lock write");
    end
    always @(negedge clk) if (lock_done) locks=locks+1;

    task check_row(input integer address, input [39:0] expected);
        begin
            read_en=1;
            read_row=address[4:0];
            @(negedge clk);
            if (read_data !== expected)
                $fatal(1,"row %0d expected %h got %h",address,expected,read_data);
            read_en=0;
        end
    endtask

    task lock_piece(input integer x,y,id, input [15:0] mask);
        begin
            lock_x=x[5:0]; lock_y=y[5:0]; lock_type=id[2:0]; lock_mask=mask;
            lock_start=1;
            @(negedge clk);
            lock_start=0;
            if (busy !== 1'b1) $fatal(1,"lock did not start");
            do @(negedge clk); while (!lock_done);
            if (busy !== 1'b0) $fatal(1,"lock_done before board ready");
        end
    endtask

    initial begin
        @(negedge clk);
        rst=0;
        do @(negedge clk); while (busy);
        for (row=0;row<20;row=row+1) check_row(row,0);
        lock_piece(8,18,2,16'h0033);
        lock_piece(-2,16,1,16'h4444);
        check_row(15,40'h0000000000);
        check_row(16,40'h0000000001);
        check_row(17,40'h0000000001);
        check_row(18,40'h2200000001);
        check_row(19,40'h2200000001);
        check_row(20,0);
        if (locks != 2) $fatal(1,"lock_done pulse count %0d",locks);

        lock_x=4; lock_y=4; lock_type=7; lock_mask=16'h0074;
        lock_start=1;
        @(negedge clk);
        lock_start=0;
        repeat (5) @(negedge clk);
        rst=1;
        @(negedge clk);
        rst=0;
        do @(negedge clk); while (busy);
        for (row=0;row<20;row=row+1) check_row(row,0);
        if (locks != 2) $fatal(1,"reset must cancel in-flight lock");
        $display("PASS A4 board: row initialization/read, signed lock, preserved cells, lock pulse, reset abort");
        $finish;
    end
    initial begin #100000; $fatal(1,"board timeout"); end
endmodule
