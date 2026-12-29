`timescale 1ns/1ps
module tb_red_controls;
    reg c=0,rst_n=1,bars=0;
    reg [2:0] k=7;
    reg [3:0] dir=15;
    reg [4:0] sw=0;
    wire [3:0] led;
    always #10 c=~c;
    game_system #(.POR_CYCLES(5),.DB_CNT(3),.REP_DELAY(100),.REP_PERIOD(50)) d(
        .CLOCK_50(c),.RESET_N(rst_n),.KEY_N(k),.DIR_N(dir),.SW(sw),.BARS(bars),.LED(led));
    integer accepted=0, paused_pulses=0, restarts=0, locks=0, busy_pause=0;
    always @(posedge d.clk) begin
        if(d.left || d.right || d.rotate) begin
            if(!d.event_ready || d.paused) $fatal(1,"delivery while busy");
            accepted=accepted+1;
        end
        if(d.pause) paused_pulses=paused_pulses+1;
        if(d.keys.want_pause && !d.paused && d.display.receiving) busy_pause=1;
        if(d.restart) restarts=restarts+1;
        if(d.game.lock_done) locks=locks+1;
    end
    task cycles(input integer n); repeat(n) @(negedge d.clk); endtask
    task tap(input integer idx);
        begin k[idx]=0;cycles(10); k[idx]=1;cycles(10); end
    endtask
    initial begin
        cycles(120);
        if(d.event_ready!==1 || d.piece!==5 || led!==1) $fatal(1,"boot");
        k[0]=0;cycles(2);k[0]=1;cycles(20);
        if(accepted!=0) $fatal(1,"bounce");
        // Same six presses as the integration review. Keep 20 clocks between taps.
        tap(2); repeat(2) tap(1); repeat(3) tap(0); cycles(100);
        if(accepted!=6 || d.px!==2 || d.game.piece_rotation!==1 || d.overflow!==0)
            $fatal(1,"six taps accepted=%d x=%d",accepted,d.px);
        $display("PASS bounce and 6/6 fast taps delivered");
        repeat(5) tap(0); cycles(100); tap(2); cycles(60);
        if(d.px!==-1 || d.game.piece_rotation!==1 || locks!=0) $fatal(1,"wall");
        dir[3]=0; cycles(170); dir[3]=1;cycles(80);
        if(d.px!==2) $fatal(1,"expected initial + 2 repeats");
        $display("PASS wall rejection without locking, right auto repeat");
        wait(d.blank_start); cycles(1); sw[2]=1;cycles(80);
        if(!busy_pause || d.paused!==1 || paused_pulses!=1 || led[1]!==1)
            $fatal(1,"missed pause");
        tap(0);cycles(60);
        sw[2]=0; cycles(80);
        if(d.paused!==0 || paused_pulses!=2 || d.px!==2) $fatal(1,"resume");
        $display("PASS SW2 pause during transfer, release resumes, no stale movement");
        sw[3]=1;cycles(200);
        if(restarts!=1 || d.px!==3 || d.game.piece_rotation!==0) $fatal(1,"restart");
        sw[3]=0;cycles(30);
        dir[0]=0;cycles(50);dir[0]=1;cycles(40);
        if(d.game.piece_rotation!==1) $fatal(1,"up");
        rst_n=0;cycles(20);
        if(led!==0 || d.active!==0) $fatal(1,"reset asserted");
        rst_n=1;cycles(120);
        if(d.event_ready!==1 || d.game.piece_rotation!==0) $fatal(1,"reset released");
        $display("PASS physical restart, directional up, KEY reset");
        $finish;
    end
    initial #30000000 $fatal(1,"timeout");
endmodule
