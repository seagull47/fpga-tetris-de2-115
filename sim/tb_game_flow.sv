`timescale 1ns/1ps
module tb_game_flow;
    reg clk=0, rst=1;
    reg left=0,right=0,rotate=0,fall_tick=0,soft_drop=0,pause=0,restart=0;
    wire event_ready,busy,game_over,paused,active_valid,landed,spawned,lock_done,clear_done;
    wire [2:0] game_state,piece_type,next_type;
    wire [1:0] piece_rotation;
    wire signed [5:0] piece_x,piece_y;
    wire [15:0] piece_mask,total_lines;
    wire [4:0] cleared_count;
    wire [31:0] score;
    wire [7:0] level;
    wire snapshot_req=1'b0;
    wire snapshot_ready,snapshot_valid,snapshot_done;
    wire [4:0] snapshot_row;
    wire [39:0] snapshot_data;
    wire cadence, cadence_every_cycle;
    reg advance=0;
    wire [2:0] rng_type, zero_seed_type;
    reg [6:0] seen=0;
    reg [2:0] expected [0:11];
    integer i=0, locks=0, landings=0, spawns=0, clears=0, previous_y;
    reg [7:0] phase=0;
    tetris_game_core dut (.*);
    piece_rng rng (.clk(clk),.rst(rst),.advance(advance),.next_type(rng_type));
    piece_rng #(.SEED(0)) zero_seed (.clk(clk),.rst(rst),.advance(advance),.next_type(zero_seed_type));
    drop_tick #(.FALL_CYCLES(4)) timer (.clk(clk),.rst(rst),.fall_tick(cadence));
    drop_tick #(.FALL_CYCLES(1)) timer_one (.clk(clk),.rst(rst),.fall_tick(cadence_every_cycle));
    always #5 clk=~clk;

    always @(negedge clk) begin
        if (spawned) spawns=spawns+1;
        if (landed) begin
            landings=landings+1;
            if (active_valid || !busy || locks != landings-1)
                $fatal(1,"bad landed event");
        end
        if (lock_done) begin
            locks=locks+1;
            if (landings != locks || clears != locks-1) $fatal(1,"lock order");
        end
        if (clear_done) begin
            clears=clears+1;
            if (clears != locks) $fatal(1,"clear order");
        end
    end

    task wait_stable;
        while (!event_ready && !game_over) @(negedge clk);
    endtask

    task drop_step;
        begin
            soft_drop=1;
            @(negedge clk);
            soft_drop=0;
            wait_stable();
        end
    endtask

    initial begin
        expected[0]=5; expected[1]=2; expected[2]=5; expected[3]=2;
        expected[4]=4; expected[5]=1; expected[6]=3; expected[7]=7;
        expected[8]=6; expected[9]=5; expected[10]=3; expected[11]=7;
        @(negedge clk);
        if (game_state !== 0 || active_valid || cadence || cadence_every_cycle
            || zero_seed_type !== 1) $fatal(1,"initial reset or zero seed");
        rst=0;
        repeat (255) begin
            if (rng_type < 1 || rng_type > 7) $fatal(1,"invalid random type");
            if (i < 12 && rng_type !== expected[i]) $fatal(1,"wrong deterministic RNG sequence");
            seen[rng_type-1]=1;
            advance=1;
            @(negedge clk);
            i=i+1;
            phase=(phase+1)%4;
            if (cadence !== (phase==0) || cadence_every_cycle !== 1'b1)
                $fatal(1,"gravity pulse cadence");
        end
        advance=0;
        if (seen !== 7'h7f || rng_type !== expected[0]) $fatal(1,"RNG cycle coverage");
        if (!event_ready || piece_type !== expected[0] || next_type !== expected[1])
            $fatal(1,"initial spawn/preview");

        pause=1; right=1; fall_tick=1;
        @(negedge clk);
        pause=0; right=0; fall_tick=0;
        if (!paused || game_state != 3 || piece_x != 3 || piece_y != 0)
            $fatal(1,"pause did not take precedence");
        drop_step();
        if (piece_y != 0) $fatal(1,"drop during pause");
        pause=1;
        @(negedge clk);
        pause=0;
        if (paused) $fatal(1,"resume");
        soft_drop=1; fall_tick=1;
        @(negedge clk);
        soft_drop=0; fall_tick=0;
        wait_stable();
        if (piece_y != 1) $fatal(1,"two drop inputs must merge");
        while (!game_over) begin
            if (piece_type !== expected[locks] || next_type !== expected[locks+1])
                $fatal(1,"spawn/preview sequence at lock %0d",locks);
            previous_y=piece_y;
            i=locks;
            drop_step();
            if (!game_over && locks==i && piece_y != previous_y+1)
                $fatal(1,"drop did not advance one cell");
        end
        if (spawns < 5 || spawns != locks || active_valid || game_state != 4)
            $fatal(1,"top-out state/counters");
        repeat (3) begin
            drop_step();
            if (!game_over || spawns != locks || score != 0 || total_lines != 0 || level != 1)
                $fatal(1,"ended state changed");
        end

        restart=1; pause=1;
        @(negedge clk);
        restart=0; pause=0;
        if (game_state != 0 || paused || active_valid) $fatal(1,"restart priority");
        wait_stable();
        if (piece_type !== expected[0] || next_type !== expected[1] || !active_valid)
            $fatal(1,"restart sequence");
        fall_tick=1;
        @(negedge clk);
        fall_tick=0; rst=1;
        @(negedge clk);
        rst=0;
        if (game_state != 0 || active_valid || score != 0 || level != 1)
            $fatal(1,"synchronous reset during movement");
        wait_stable();
        if (piece_type !== expected[0] || piece_y !== 0) $fatal(1,"reset spawn");
        $display("PASS A6 flow: deterministic RNG, cadence, spawn/preview, pause, lock order, top-out, restart/reset");
        $finish;
    end
    initial begin #500000; $fatal(1,"flow timeout"); end
endmodule
