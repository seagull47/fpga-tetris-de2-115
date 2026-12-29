`timescale 1ns/1ps
module tb_tetris_game_core;
    localparam [4:0] LEFT=5'b10000, RIGHT=5'b01000, TURN=5'b00100,
                     FALL=5'b00010, SOFT=5'b00001;
    reg clk=0, rst=1, left=0, right=0, rotate=0, fall_tick=0, soft_drop=0;
    reg pause=0, restart=0, snapshot_req=0;
    wire event_ready,busy,game_over,paused,active_valid,landed,spawned,lock_done,clear_done;
    wire snapshot_ready,snapshot_valid,snapshot_done;
    wire [2:0] game_state,piece_type,next_type;
    wire [1:0] piece_rotation;
    wire signed [5:0] piece_x,piece_y;
    wire [15:0] piece_mask,total_lines;
    wire [4:0] cleared_count,snapshot_row;
    wire [39:0] snapshot_data;
    wire [31:0] score;
    wire [7:0] level;

    reg [39:0] model_board [0:19];
    reg [63:0] shapes [1:7];
    reg [7:0] model_rng;
    integer px, py, pr, id, lines, points, last_clear, locks;
    integer completed_locks=0, row;
    bit ended;
    tetris_game_core dut (.*);
    always #5 clk=~clk;

    `include "tetris_replay.svh"

    always @(posedge clk) begin
        if (dut.motion_read_en && dut.snapshot_read)
            $fatal(1,"motion and snapshot competed for the board read port");
        if (dut.board.read_en && (dut.board.read_row < 20) !== 1'b1)
            $fatal(1,"illegal requested row");
        if (!dut.reset_game && (dut.board.read_address < 20) !== 1'b1)
            $fatal(1,"illegal physical read row");
        if (!dut.reset_game && (dut.board.zero_row || dut.board.copy_row ||
                                dut.board.state == dut.board.WRITE_CELL))
            if ((dut.board.row_address < 20) !== 1'b1)
                $fatal(1,"illegal physical write row");
    end
    always @(negedge clk) if (lock_done) completed_locks=completed_locks+1;

    function automatic [15:0] shape(input integer kind, turn);
        shape=shapes[kind][16*turn+:16];
    endfunction

    function automatic bit fits(input integer x,y,turn,kind);
        reg [15:0] mask;
        integer k,c,r;
        begin
            mask=shape(kind,turn);
            fits=1;
            for (k=0;k<16;k=k+1) if (mask[k]) begin
                c=x+k%4;
                r=y+k/4;
                if (c<0 || c>=10 || r<0 || r>=20)
                    fits=0;
                else if (model_board[r][4*c+:4] != 0)
                    fits=0;
            end
        end
    endfunction

    function automatic integer preview;
        preview=model_rng%8==0 ? 7 : model_rng%8;
    endfunction

    task model_spawn;
        begin
            id=preview();
            px=id==2 ? 4 : 3;
            py=0;
            pr=0;
            ended=!fits(px,py,pr,id);
            if (!ended)
                model_rng=(model_rng*2) | (model_rng[7]^model_rng[5]^model_rng[4]^model_rng[3]);
        end
    endtask

    task model_lock;
        integer r,c,k,j,base;
        bit full;
        reg [15:0] mask;
        begin
            locks=locks+1;
            mask=shape(id,pr);
            for (k=0;k<16;k=k+1) if (mask[k])
                model_board[py+k/4][4*(px+k%4)+:4]=id[3:0];

            // Reference deletes a row by shifting every row above it once.
            r=19;
            last_clear=0;
            while (r>=0) begin
                full=1;
                for (c=0;c<10;c=c+1)
                    if (model_board[r][4*c+:4]==0) full=0;
                if (full) begin
                    for (j=r;j>0;j=j-1) model_board[j]=model_board[j-1];
                    model_board[0]=0;
                    last_clear=last_clear+1;
                end else r=r-1;
            end
            case (last_clear)
                1: base=100;
                2: base=300;
                3: base=500;
                4: base=800;
                default: base=0;
            endcase
            points=points+base*(1+lines/10);
            lines=lines+last_clear;
            model_spawn();
        end
    endtask

    task check_core;
        begin
            if (game_over !== ended || active_valid !== !ended || busy !== 0
                || next_type !== preview() || game_state !== (ended ? 3'd4 : 3'd1)
                || score !== points || total_lines !== lines || level !== 1+lines/10
                || completed_locks != locks)
                $fatal(1,"game metadata mismatch at lock %0d (lines %0d/%0d, score %0d/%0d)",
                       locks,total_lines,lines,score,points);
            if (!ended && (piece_type !== id || piece_x !== px || piece_y !== py
                || piece_rotation !== pr || piece_mask !== shape(id,pr)))
                $fatal(1,"pose mismatch at lock %0d: got %0d (%0d,%0d) r%0d, expected %0d (%0d,%0d) r%0d",
                       locks,piece_type,piece_x,piece_y,piece_rotation,id,px,py,pr);
        end
    endtask

    task wait_stable;
        while (!event_ready && !game_over) @(negedge clk);
    endtask

    task action(input [4:0] events);
        integer candidate_x,candidate_r;
        reg signed [5:0] previous_x,previous_y;
        reg [1:0] previous_rotation;
        begin
            if (!event_ready) $fatal(1,"fixture sent action while busy");
            previous_x=piece_x;
            previous_y=piece_y;
            previous_rotation=piece_rotation;
            candidate_x=px;
            candidate_r=pr;
            if (events[4] != events[3])
                candidate_x=events[4] ? px-1 : px+1;
            else if (events[2]) candidate_r=(pr+1)%4;
            if (fits(candidate_x,py,candidate_r,id)) begin
                px=candidate_x;
                pr=candidate_r;
            end
            if (events[1:0]!=0) begin
                if (fits(px,py+1,pr,id)) py=py+1;
                else model_lock();
            end
            {left,right,rotate,fall_tick,soft_drop}=events;
            @(negedge clk);
            {left,right,rotate,fall_tick,soft_drop}=0;
            // A request pulsed during an action must not start a partial snapshot.
            if (snapshot_ready) $fatal(1,"snapshot offered during action");
            snapshot_req=1;
            @(negedge clk);
            snapshot_req=0;
            wait_stable();
            if (snapshot_valid) $fatal(1,"snapshot accepted while busy");
            check_core();
            if (trace_fd != 0) begin
                if (!trace_events[TRACE_LOCK]) begin
                    trace_events[TRACE_MOVE] = piece_x != previous_x;
                    trace_events[TRACE_ROTATE] = piece_rotation != previous_rotation;
                    trace_events[TRACE_DROP] = piece_y > previous_y;
                end
                trace_events[TRACE_END] = game_over;
                capture();
            end
        end
    endtask

    task capture;
        integer r;
        time sample_ns;
        reg [96:0] metadata;
        begin
            metadata={active_valid,piece_type,piece_rotation,piece_x,piece_y,piece_mask,next_type,
                      game_state,total_lines,score,level,paused};
            if (!snapshot_ready) $fatal(1,"snapshot unavailable at stable point");
            snapshot_req=1;
            right=1; // Accepted snapshot takes priority over game actions.
            @(posedge clk);
            if (snapshot_ready !== 1'b1) $fatal(1,"snapshot request was not accepted");
            sample_ns=$time;
            @(negedge clk);
            snapshot_req=0;
            right=0;
            if (snapshot_valid || event_ready || snapshot_ready || !busy)
                $fatal(1,"snapshot request/first-row timing");
            for (r=0;r<20;r=r+1) begin
                @(negedge clk);
                if (snapshot_valid !== 1'b1 || snapshot_row !== r[4:0]
                    || snapshot_data !== model_board[r] || snapshot_done !== (r==19))
                    $fatal(1,"snapshot row %0d at lock %0d: expected %h got %h",
                           r,locks,model_board[r],snapshot_data);
                if (metadata !== {active_valid,piece_type,piece_rotation,piece_x,piece_y,piece_mask,
                                  next_type,game_state,total_lines,score,level,paused})
                    $fatal(1,"snapshot metadata changed while reading");
                if (trace_fd != 0) trace_rows[r]=snapshot_data;
            end
            @(negedge clk);
            if (snapshot_valid || !snapshot_ready) $fatal(1,"snapshot did not terminate");
            if (!paused) check_core();
            if (trace_fd != 0) trace_publish(sample_ns/10+1, sample_ns);
        end
    endtask

    task place(input integer kind,x,turn,expected_clear);
        integer previous_locks;
        begin
            if (ended || id!=kind) $fatal(1,"script piece type mismatch");
            repeat (turn) action(TURN);
            if (pr!=turn) $fatal(1,"script rotation was blocked");
            while (px>x) action(LEFT);
            while (px<x) action(RIGHT);
            previous_locks=locks;
            while (locks==previous_locks) action(FALL);
            if (last_clear!=expected_clear || cleared_count!==expected_clear)
                $fatal(1,"script expected %0d cleared, model/core %0d/%0d",
                       expected_clear,last_clear,cleared_count);
            if (trace_fd == 0) capture();
        end
    endtask

    task reset_model;
        begin
            for (row=0;row<20;row=row+1) model_board[row]=0;
            model_rng=8'hA5;
            points=0; lines=0; locks=0; last_clear=0; completed_locks=0;
            model_spawn();
        end
    endtask

    initial begin
        shapes[1]=64'h2222_0f00_4444_00f0;
        shapes[2]=64'h0033_0033_0033_0033;
        shapes[3]=64'h0232_0270_0262_0072;
        shapes[4]=64'h0231_0360_0462_0036;
        shapes[5]=64'h0132_0630_0264_0063;
        shapes[6]=64'h0322_0470_0226_0071;
        shapes[7]=64'h0223_0170_0622_0074;
        reset_model();
        @(negedge clk);
        rst=0;
        wait_stable();
        check_core();
        action(LEFT | TURN | FALL);
        action(LEFT | RIGHT | TURN | SOFT);
        if (piece_x != 2 || piece_y != 2 || piece_rotation != 1)
            $fatal(1,"action priority");
        restart=1;
        @(negedge clk);
        restart=0;
        reset_model();
        wait_stable();

        trace_open();
        if (trace_fd != 0) begin
            capture();
            pause=1;
            @(negedge clk);
            pause=0;
            if (paused !== 1'b1 || game_state !== 3'd3) $fatal(1,"replay pause failed");
            trace_events[TRACE_PAUSE]=1;
            capture();
            pause=1;
            @(negedge clk);
            pause=0;
            if (paused !== 1'b0 || game_state !== 3'd1) $fatal(1,"replay resume failed");
            trace_events[TRACE_RESUME]=1;
            capture();
        end

        // Legal actions only, no writes into the DUT's internal board.
        place(5, 0, 0, 0);
        place(2, 8, 0, 0);
        place(5, 2, 0, 0);
        place(2, 6, 0, 0);
        place(4, 3, 1, 1);
        place(1, 5, 0, 0);
        place(3, -1, 1, 1);
        place(7, 4, 0, 0);
        place(6, 7, 2, 0);
        place(5, 1, 0, 1);
        place(3, 2, 2, 1);
        place(7, -1, 1, 0);
        place(6, 8, 3, 0);
        place(5, 6, 1, 0);
        place(3, 4, 2, 1);
        place(6, 1, 0, 1);
        place(4, 6, 0, 0);
        place(1, 2, 0, 1);
        place(3, 3, 0, 0);
        place(7, 6, 2, 0);
        place(7, 8, 3, 0);
        place(6, 0, 0, 1);
        place(5, 0, 0, 0);
        place(3, 2, 2, 0);
        place(7, 5, 2, 2);
        if (locks!=25 || lines!=10 || points!=1100 || level!=2)
            $fatal(1,"25-piece scripted game tally");
        while (!ended) action(FALL);
        if (trace_fd != 0) trace_close();
        capture();
        capture();

        // Restart during a partial snapshot aborts it and clears all state.
        snapshot_req=1;
        @(negedge clk);
        snapshot_req=0;
        repeat (2) @(negedge clk);
        if (!snapshot_valid || snapshot_done) $fatal(1,"partial snapshot fixture");
        restart=1;
        @(negedge clk);
        restart=0;
        if (snapshot_valid || snapshot_done || game_over) $fatal(1,"snapshot restart abort");
        reset_model();
        wait_stable();
        capture();
        $display("PASS A7 core: reference-model game, 25 placements, single/double clears, level-up, top-out, coherent snapshot");
        $finish;
    end
    initial begin #2000000; $fatal(1,"core integration timeout"); end
endmodule
