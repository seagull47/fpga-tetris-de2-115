`timescale 1ns/1ps
module tb_piece_motion;
    reg clk=0, rst=1, start=0, spawn=0, left=0, right=0, rotate=0, down=0;
    reg [2:0] piece_type;
    reg signed [5:0] x,y;
    reg [1:0] rotation;
    wire read_en, blocked, done;
    wire [4:0] read_row;
    reg [39:0] read_data;
    wire signed [5:0] result_x,result_y;
    wire [1:0] result_rotation;
    reg [39:0] rows [0:19];
    integer id, turn, row;
    piece_motion dut (.*);
    always #5 clk=~clk;
    always @(posedge clk) if (read_en) begin
        if ((read_row < 20) !== 1'b1) $fatal(1,"illegal probe row");
        read_data <= rows[read_row];
    end

    task run(input [4:0] action, input integer ex, ey, er, input bit eb);
        begin
            {spawn,left,right,rotate,down}=action;
            start=1;
            @(negedge clk);
            start=0;
            do @(negedge clk); while (!done);
            if (result_x !== ex[5:0] || result_y !== ey[5:0]
                || result_rotation !== er[1:0] || blocked !== eb)
                $fatal(1,"type %d action %b: wanted %d,%d,%d,%b, got %d,%d,%d,%b",
                       piece_type,action,ex,ey,er,eb,result_x,result_y,result_rotation,blocked);
            x=result_x;
            y=result_y;
            rotation=result_rotation;
        end
    endtask

    initial begin
        for (row=0;row<20;row=row+1) rows[row]=0;
        @(negedge clk);
        rst=0;
        for (id=1;id<=7;id=id+1) begin
            piece_type=id[2:0];
            run(5'b10000,id==2 ? 4 : 3,0,0,0);
            run(5'b01001,id==2 ? 3 : 2,1,0,0);
            run(5'b00110,id==2 ? 4 : 3,1,0,0);
            for (turn=1;turn<=4;turn=turn+1)
                run(5'b00010,id==2 ? 4 : 3,1,turn%4,0);
        end
        piece_type=1;
        x=-2; y=0; rotation=1;
        run(5'b01000,-2,0,1,0);
        run(5'b00010,-2,0,1,0); // Target horizontal pose crosses left wall.
        x=7; y=16; rotation=1;
        run(5'b00100,7,16,1,0);
        run(5'b00001,7,16,1,1);
        run(5'b00010,7,16,1,0); // Horizontal target crosses right wall.
        x=3; y=18; rotation=0;
        run(5'b00010,3,18,0,0); // Vertical target crosses bottom.
        piece_type=3;
        x=-1; y=4; rotation=1;
        run(5'b01000,-1,4,1,0);
        run(5'b00010,-1,4,1,0);
        x=8; y=17; rotation=3;
        run(5'b00100,8,17,3,0);
        run(5'b00010,8,17,3,0);
        // Occupancy model verifies fall uses the accepted horizontal position.
        piece_type=2;
        x=4; y=5; rotation=0;
        rows[7][6*4+:4]=4'd7;
        run(5'b00101,5,5,0,1);
        run(5'b01001,4,6,0,0);
        rows[0][4*4+:4]=4'd3;
        run(5'b10000,4,0,0,1);
        $display("PASS A3.2 motion: seven types, rotation cycle, signed bounds, priorities, occupied rows");
        $finish;
    end
    initial begin #100000; $fatal(1,"motion timeout"); end
endmodule
