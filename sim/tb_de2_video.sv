`timescale 1ns/1ps
// Test true scan periods. Only gravity pulses are accelerated to set up a lock.
module tb_de2_video;
    reg c=0, bars=0;
    always #10 c=~c;
    reg [3:0] dir=15;
    reg [4:0] sw=0;
    wire [7:0] r,g,b;
    wire [15:0] rgb={r[7:3],g[7:2],b[7:3]};
    wire dac,blank_n,sync_n;
    wire [3:0] led;
    wire hs,vs;
    hnu_de2 #(.POR_CYCLES(8),.DB_CNT(3)) d(
        .CLOCK_50(c),.KEY(dir),.SW(sw),.SW17(bars),.LEDG(led),
        .VGA_R(r),.VGA_G(g),.VGA_B(b),.VGA_CLK(dac),.VGA_BLANK_N(blank_n),.VGA_SYNC_N(sync_n),.VGA_HS(hs),.VGA_VS(vs));
    integer i,x,y,n=0,fd,locks=0,held=0,pubs=0,aborts=0,received=0;
    always @(posedge d.system_i.clk) begin
        if(d.system_i.game.lock_done) locks=locks+1;
        if(d.system_i.published) pubs=pubs+1;
        if(d.system_i.req && !d.system_i.ready) held=held+1;
        if(d.system_i.req && d.system_i.ready) received=0;
        if(d.system_i.valid) begin
            if(d.system_i.row!==received[4:0]) $fatal(1,"snapshot order");
            received=received+1;
        end
        if(d.system_i.restart && d.system_i.display.receiving && received>0 && received<20) aborts=aborts+1;
    end
    task cycles(input integer k); repeat(k) @(negedge d.system_i.clk); endtask
    task start_scan;
        // x=799, then 0, 1, 2. Output at internal x=2 is the registered pixel 0.
        begin @(posedge d.system_i.frame_end); cycles(4); end
    endtask
    initial begin
        wait(d.system_i.event_ready===1);
        // Move just before blank, then restore x after the request.
        wait(d.system_i.y==479 && d.system_i.x==786); cycles(1);
        dir[1]=0; cycles(12); dir[1]=1; cycles(80);
        if(held==0 || !d.system_i.display.complete || d.system_i.px!==2) $fatal(1,"busy retry");
        dir[2]=0; cycles(12); dir[2]=1; cycles(80);
        start_scan();
        if(d.system_i.origin_x!==2 || d.system_i.px!==3 || pubs!=1) $fatal(1,"snapshot metadata");
        $display("PASS request held for %0d cycles, pose frozen at acceptance",held);
        repeat(19) begin
            while(!d.system_i.event_ready) cycles(1);
            force d.system_i.keys.tick=1'b1; cycles(1); release d.system_i.keys.tick; cycles(1);
        end
        cycles(200);
        if(locks!=1 || d.system_i.piece!==2 || d.system_i.game.board.rows[19]!==40'h0000550000)
            $fatal(1,"lock/setup");
        start_scan();
        if(d.system_i.shown!==2 || d.system_i.shape!==16'h0033 || d.system_i.stage_num!==1 || pubs!=2)
            $fatal(1,"metadata not updated");
        fd=$fopen("video.rgb","wb");
        if(!fd) $fatal(1,"frame file");
        for(i=0;i<420000;i=i+1) begin
            x=i%800; y=i/800;
            #1;
            if(dac!==1 || sync_n!==0 || blank_n!==(x<640 && y<480))
                $fatal(1,"DAC control");
            if(r[2:0]!==r[7:5] || g[1:0]!==g[7:6] || b[2:0]!==b[7:5]) $fatal(1,"RGB expansion");
            if(hs!==!(x>=656 && x<752) || vs!==!(y>=490 && y<492))
                $fatal(1,"sync at %d,%d",x,y);
            if(^rgb===1'bx) $fatal(1,"X pixel");
            if(x<640 && y<480) begin
                $fwrite(fd,"%c%c%c",r,g,b);
                n=n+1;
            end else if(rgb!==0) $fatal(1,"blank");
            // Sample all 200 cell centers using independent expected colors.
            if(x>=128 && x<288 && y>=80 && y<400 && x%16==8 && y%16==8) begin
                if((x==200 || x==216) && (y==88 || y==104)) begin
                    if(rgb!==16'hfeca) $fatal(1,"missing new O");
                end else if((y==376 && (x==184 || x==200)) || (y==392 && (x==200 || x==216))) begin
                    if(rgb!==16'hf30e) $fatal(1,"missing landed Z");
                end else if(rgb!==16'h10e7) $fatal(1,"spurious cell");
            end
            // Interrupt the NEXT transfer with a real debounced restart.
            if(x==0 && y==480) sw[3]=1;
            if(x==300 && y==480) begin sw[3]=0; bars=1; end
            cycles(1);
        end
        $fclose(fd);
        if(n!=307200 || aborts!=1 || pubs!=2 || d.system_i.shown!==2 || d.system_i.piece!==5)
            $fatal(1,"restart or partial frame");
        $display("PASS DE2 RGB888, blank and sync, 420000 clocks, 307200 visible, 200 cell centers, atomic Z lock + O spawn");
        cycles(40);
        if(rgb!==16'hffff) $fatal(1,"white bar");
        cycles(80);
        if(rgb!==16'hffe0) $fatal(1,"yellow bar");
        bars=0;
        start_scan();
        if(pubs!=3 || d.system_i.shown!==5 || d.system_i.display.receiving || d.system_i.bars1 ||
           d.system_i.display.banks[{d.system_i.display.front,5'd19}]!==0) $fatal(1,"no recovery");
        $display("PASS restart in flight, no partial publish, color bars, next frame recovery");
        dir[3]=0;cycles(15);dir[3]=1;cycles(50);
        if(d.system_i.game.piece_rotation!==1) $fatal(1,"KEY3");
        sw[2]=1;cycles(40);if(led[1]!==1) $fatal(1,"pause");
        sw[2]=0;cycles(40);if(led[1]!==0) $fatal(1,"resume");
        dir[0]=0;cycles(20);if(led!==0) $fatal(1,"reset");
        dir[0]=1;cycles(100);if(led[0]!==1) $fatal(1,"release");
        $display("PASS DE2 KEY0/3 and SW2");
        $finish;
    end
    initial #100000000 $fatal(1,"timeout");
endmodule
