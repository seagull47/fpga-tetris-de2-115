`timescale 1ns/1ps
`default_nettype none

module tb_snapshot_interface;
    reg clk = 0, rst = 1, restart = 0;
    reg left = 0, right = 0, pause = 0, soft_drop = 0, snapshot_req = 0;
    wire event_ready, busy, paused, landed, active_valid;
    wire snapshot_ready, snapshot_valid, snapshot_done;
    wire [4:0] snapshot_row;
    wire [39:0] snapshot_data;
    wire [2:0] piece_type, next_type, game_state;
    wire [1:0] piece_rotation;
    wire signed [5:0] piece_x, piece_y;
    wire [15:0] piece_mask, total_lines;
    wire [31:0] score;
    wire [7:0] level;
    wire [96:0] metadata = {active_valid, piece_type, piece_rotation, piece_x, piece_y,
                           piece_mask, next_type, game_state, total_lines, score, level, paused};
    reg [96:0] accepted_metadata;
    bit expect_locked_z = 0, accepted_locked_z, in_flight = 0;
    integer cycle = 0, first_sample, row_index;
    integer accepted = 0, completed = 0, aborted = 0, rejected = 0;
    integer drop_index;

    tetris_game_core dut (
        .clk(clk), .rst(rst), .restart(restart),
        .left(left), .right(right), .rotate(1'b0), .fall_tick(1'b0),
        .soft_drop(soft_drop), .pause(pause),
        .event_ready(event_ready), .busy(busy), .paused(paused), .landed(landed),
        .active_valid(active_valid), .piece_type(piece_type), .piece_rotation(piece_rotation),
        .piece_x(piece_x), .piece_y(piece_y), .piece_mask(piece_mask),
        .next_type(next_type), .game_state(game_state), .total_lines(total_lines),
        .score(score), .level(level), .snapshot_req(snapshot_req),
        .snapshot_ready(snapshot_ready), .snapshot_valid(snapshot_valid),
        .snapshot_row(snapshot_row), .snapshot_data(snapshot_data), .snapshot_done(snapshot_done)
    );
    always #5 clk = ~clk;

    function automatic [39:0] expected_row(input integer row, input bit locked_z);
        begin
            expected_row = 40'd0;
            if (locked_z && row == 18)
                expected_row = 40'h0000055000; // Z at columns 3 and 4.
            if (locked_z && row == 19)
                expected_row = 40'h0000550000; // Z at columns 4 and 5.
        end
    endfunction

    // Sample before NBA updates, exactly as a registered display receiver would.
    always @(posedge clk) begin
        cycle = cycle + 1;
        if (rst || restart) begin
            if (snapshot_ready !== 1'b0 || event_ready !== 1'b0)
                $fatal(1, "reset edge advertised a handshake");
            if (in_flight) aborted = aborted + 1;
            in_flight = 0;
        end else begin
            if (in_flight && metadata !== accepted_metadata)
                $fatal(1, "snapshot metadata changed before delivery finished");
            if (in_flight && cycle >= first_sample) begin
                if (snapshot_valid !== 1'b1 || snapshot_row !== row_index[4:0]
                    || snapshot_done !== (row_index == 19)
                    || snapshot_data !== expected_row(row_index, accepted_locked_z))
                    $fatal(1, "cycle %0d row %0d: valid=%b row=%0d done=%b data=%h",
                           cycle, row_index, snapshot_valid, snapshot_row, snapshot_done, snapshot_data);
                if (snapshot_ready !== 1'b0 || event_ready !== 1'b0 || busy !== 1'b1)
                    $fatal(1, "snapshot released ownership before the final row was sampled");
                if (row_index == 19) begin
                    completed = completed + 1;
                    in_flight = 0;
                end
                row_index = row_index + 1;
            end else if ({snapshot_valid,snapshot_done} !== 2'b00) begin
                $fatal(1, "unexpected row before or outside an accepted stream");
            end
            if (snapshot_req && snapshot_ready) begin
                if (in_flight || event_ready !== 1'b0)
                    $fatal(1, "snapshot acceptance did not take priority");
                accepted = accepted + 1;
                in_flight = 1;
                accepted_metadata = metadata;
                accepted_locked_z = expect_locked_z;
                first_sample = cycle + 2;
                row_index = 0;
            end else if (snapshot_req) begin
                rejected = rejected + 1;
            end
        end
    end

    task wait_ready;
        while (snapshot_ready !== 1'b1) @(negedge clk);
    endtask

    task request;
        begin
            snapshot_req = 1;
            @(negedge clk);
            snapshot_req = 0;
        end
    endtask

    task drop_step;
        begin
            soft_drop = 1;
            @(negedge clk);
            soft_drop = 0;
        end
    endtask

    initial begin
        @(negedge clk);
        rst = 0;
        request(); // Initialization is busy.
        wait_ready();
        if (accepted != 0 || piece_type !== 3'd5)
            $fatal(1, "initialization request or default fixture");

        // An unbuffered action and a request pulsed during a move are dropped.
        drop_step();
        if (snapshot_ready !== 1'b0 || event_ready !== 1'b0)
            $fatal(1, "motion should make both ports busy");
        left = 1;
        request();
        left = 0;
        wait_ready();
        if (accepted != 0 || piece_x !== 6'sd3 || piece_y !== 6'sd1)
            $fatal(1, "busy request or movement was replayed");

        for (drop_index = 1; drop_index < 18; drop_index = drop_index + 1) begin
            drop_step();
            wait_ready();
        end
        drop_step();
        while (landed !== 1'b1) @(negedge clk);
        if (snapshot_ready !== 1'b0) $fatal(1, "landing cannot expose a partial board");
        request(); // A pulse at the start of locking cannot be replayed later.
        wait_ready();
        expect_locked_z = 1;
        if (accepted != 0 || piece_type !== 3'd2)
            $fatal(1, "lock-time request was accepted or the next piece did not spawn");

        // A fresh request on the earliest ready edge starts a separate stream.
        right = 1;
        request();
        right = 0;
        wait_ready();
        if (completed != 1 || piece_x !== 6'sd4) $fatal(1, "first snapshot or priority");
        request();
        while (snapshot_done !== 1'b1) @(negedge clk);
        request(); // The final row is still being delivered on this edge.
        if (accepted != 2 || completed != 2 || snapshot_ready !== 1'b1)
            $fatal(1, "last-row request was queued or accepted early");
        repeat (2) @(negedge clk);
        if (accepted != 2) $fatal(1, "rejected request replayed after ready");

        // A held-high request is accepted again on the next eligible edge.
        snapshot_req = 1;
        @(negedge clk);
        wait_ready();
        if (accepted != 3 || completed != 3) $fatal(1, "held request, first stream");
        @(negedge clk);
        snapshot_req = 0;
        if (accepted != 4) $fatal(1, "held request did not retrigger on ready");
        wait_ready();
        if (completed != 4) $fatal(1, "held request, second stream");

        pause = 1;
        @(negedge clk);
        pause = 0;
        if (paused !== 1'b1 || snapshot_ready !== 1'b1 || event_ready !== 1'b1)
            $fatal(1, "paused core must offer snapshot and accept resume");
        request();
        repeat (3) @(negedge clk);
        if (snapshot_valid !== 1'b1 || snapshot_done !== 1'b0)
            $fatal(1, "expected a partial snapshot before reset");
        rst = 1;
        snapshot_req = 1;
        #1;
        if (snapshot_valid !== 1'b1) $fatal(1, "stream state reset before the clock edge");
        @(negedge clk);
        rst = 0;
        snapshot_req = 0;
        expect_locked_z = 0;
        if ({snapshot_valid,snapshot_done,paused} !== 3'b000 || aborted != 1)
            $fatal(1, "reset did not abort the partial snapshot");
        wait_ready();

        // Restart wins over a new request even when the board was ready.
        restart = 1;
        request();
        restart = 0;
        wait_ready();
        request();
        wait_ready();
        if (accepted != 6 || completed != 5 || aborted != 1 || rejected < 4
            || piece_type !== 3'd5 || piece_y !== 6'sd0)
            $fatal(1, "snapshot totals or post-reset board");
        $display("PASS snapshot interface: 6 accepted, 5 complete, 1 reset-aborted; busy rejection, consecutive requests, row timing and data");
        $finish;
    end

    initial begin #100000; $fatal(1, "snapshot interface timeout"); end
endmodule

`default_nettype wire
