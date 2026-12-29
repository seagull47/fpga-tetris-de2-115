`timescale 1ns/1ps
// Only physical pins drive the design. Scale the timer to ten clocks per ms.
module tb_red_round;
    reg clock50=0;
    reg [4:0] sw=0;
    reg [3:0] dir=15;
    wire [3:0] leds;
    always #10 clock50=~clock50;
    game_system #(.TIMEBASE(10000),.POR_CYCLES(10),.DB_CNT(3)) d(
        .CLOCK_50(clock50),.RESET_N(1'b1),.KEY_N(3'b111),.DIR_N(dir),
        .SW(sw),.BARS(1'b0),.LED(leds));
    integer ticks=0,locks=0,spawns=0;
    always @(posedge d.clk) begin
        ticks=ticks+1;
        if(d.game.lock_done) locks=locks+1;
        if(d.game.spawned) spawns=spawns+1;
    end
    task interval(input integer ms);
        integer start;
        begin
            repeat(20) @(negedge d.clk);
            @(posedge d.keys.tick); start=ticks;
            @(posedge d.keys.tick);
            if(ticks-start!=ms*10) $fatal(1,"expected %0d ms, clocks=%0d",ms,ticks-start);
        end
    endtask
    initial begin
        wait(d.event_ready===1);
        interval(800); sw=1;interval(500);sw=2;interval(300);sw=3;interval(150);
        sw=16;interval(40);sw=0;dir[1]=0;interval(40);
        wait(d.over===1);repeat(30) @(negedge d.clk);
        if(locks<5 || locks!=spawns || leds[2]!==1 || d.overflow!==0) $fatal(1,"top out");
        @(posedge d.published); @(negedge d.clk);
        if(d.ended!==1 || d.shape!==0 || d.display.banks[{d.display.front,5'd19}]===0)
            $fatal(1,"final frame");
        $display("PASS all 4 speeds, SW and down fast fall, %0d locks, final board and GAME OVER",locks);
        dir=15;sw=12;repeat(200) @(negedge d.clk);
        if(d.over!==0 || leds[2:1]!==2'b01 || d.py!==0 || d.piece!==5)
            $fatal(1,"restart with pause held");
        sw=0;repeat(100) @(negedge d.clk);
        if(d.paused!==0 || !d.event_ready) $fatal(1,"unpause");
        $display("PASS restart with pause held, then resume");
        $finish;
    end
    initial #50000000 $fatal(1,"timeout");
endmodule
