`timescale 1ns/1ps
module tb_red_protocol;
    reg clk=0,reset=1,restart=0,blank_start=0,frame_end=0,ready=0,valid=0,done=0;
    reg [4:0] row=0,scan_row=0;
    reg [39:0] data=0;
    reg [31:0] score=0;
    reg [15:0] lines=0;
    reg [7:0] level=0;
    reg [2:0] piece=1;
    wire req,published;
    wire [29:0] cells;
    wire [39:0] digits;
    wire [19:0] ld;
    wire [11:0] lv;
    wire [2:0] shown;
    always #5 clk=~clk;
    snapshot_display d(.clk(clk),.reset(reset),.restart(restart),.blank_start(blank_start),
        .frame_end(frame_end),.req(req),.ready(ready),.valid(valid),.done(done),
        .row(row),.data(data),.piece(piece),.next_piece(3'd2),.px(-6'sd1),.py(6'd0),
        .mask(16'h4444),.score(score),.lines(lines),.level(level),.paused(1'b0),
        .over(1'b0),.scan_row(scan_row),.cells(cells),.show_piece(shown),
        .show_score(digits),.show_lines(ld),.show_level(lv),.published(published));
    integer n;
    task step; @(negedge clk); endtask
    task send(input integer mode);
        begin
            ready=0; blank_start=1;step();blank_start=0;
            repeat(8) begin step(); if(req!==1) $fatal(1,"early withdrawal"); end
            ready=1;step();ready=0;
            if(req!==0) $fatal(1,"handshake");
            for(n=0;n<20;n=n+1) begin
                valid=1;row=n;data={10{4'h6}};done=n==19;
                if(mode==1 && n==9) row=8;
                if(mode==2 && n==7) done=1;
                if(mode==3 && n>=16) valid=0;
                if(mode==4 && n==19) row=20;
                step();
            end
            valid=0;done=0; repeat(20) step();
            frame_end=1; step(); frame_end=0;step_ok(mode);
            scan_row=19;step();
            if(cells!=={10{3'd6}}) $fatal(1,"readback");
        end
    endtask
    task step_ok(input integer mode);
        if(published!==(mode==0)) $fatal(1,"commit mode %0d",mode);
    endtask
    initial begin
        repeat(3) step();reset=0;
        score=32'hffffffff;lines=65535;level=255;send(0);
        if(digits!==40'h4294967295 || ld!==20'h65535 || lv!==12'h255) $fatal(1,"BCD max");
        score=1100;lines=10;level=2;piece=4;
        send(1);send(2);send(3);send(4);
        if(shown!==1 || digits!==40'h4294967295) $fatal(1,"torn metadata");
        send(0);
        if(shown!==4 || digits!==40'h1100 || ld!==20'h10 || lv!==12'h2) $fatal(1,"BCD update");
        $display("PASS reject duplicate, early done, truncated, out-of-range rows; atomic metadata, full BCD range");
        $finish;
    end
    initial #50000 $fatal(1,"timeout");
endmodule
