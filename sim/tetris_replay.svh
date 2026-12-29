// Included only by the A7 testbench. The reference model is never serialized.
localparam TRACE_MOVE=0, TRACE_ROTATE=1, TRACE_DROP=2, TRACE_LANDED=3,
           TRACE_LOCK=4, TRACE_CLEAR=5, TRACE_SPAWN=6, TRACE_PAUSE=7,
           TRACE_RESUME=8, TRACE_END=9;
integer trace_fd = 0, trace_frames = 0, trace_cleared = 0;
reg [9:0] trace_events = 0;
reg [39:0] trace_rows [0:19];
string trace_path;
wire [15:0] trace_next_mask;
piece_rom preview_shape (.piece_type(next_type), .rotation(2'd0), .piece_mask(trace_next_mask));

always @(posedge clk) if (trace_fd != 0 && !rst && !restart) begin
    if (landed) trace_events[TRACE_LANDED] = 1;
    if (lock_done) trace_events[TRACE_LOCK] = 1;
    if (clear_done && cleared_count != 0) begin
        trace_events[TRACE_CLEAR] = 1;
        trace_cleared = cleared_count;
    end
    if (spawned) trace_events[TRACE_SPAWN] = 1;
end

function automatic string trace_name(input integer event_id);
    case (event_id)
        TRACE_MOVE: trace_name = "move";
        TRACE_ROTATE: trace_name = "rotate";
        TRACE_DROP: trace_name = "drop";
        TRACE_LANDED: trace_name = "landed";
        TRACE_LOCK: trace_name = "lock";
        TRACE_CLEAR: trace_name = "clear";
        TRACE_SPAWN: trace_name = "spawn";
        TRACE_PAUSE: trace_name = "pause";
        TRACE_RESUME: trace_name = "resume";
        TRACE_END: trace_name = "game_over";
        default: trace_name = "unknown";
    endcase
endfunction

task trace_open;
    begin
        if ($value$plusargs("replay=%s", trace_path)) begin
            trace_fd = $fopen(trace_path,"w");
            if (trace_fd == 0) $fatal(1,"Cannot open replay: %s",trace_path);
            $fdisplay(trace_fd, "{\"kind\":\"header\",\"schema\":1,\"source\":\"Icarus Verilog: tetris_game_core public snapshot\",\"scenario\":\"A7 fixed-seed full game\",\"clock_period_ns\":10}");
        end
    end
endtask

task trace_publish(input integer sample_cycle, input time sample_ns);
    integer row,col,event_id;
    bit first_event;
    begin
        $fwrite(trace_fd, "{\"kind\":\"frame\",\"index\":%0d,\"cycle\":%0d,\"time_ns\":%0d,\"board\":[",
                trace_frames,sample_cycle,sample_ns);
        for (row=0;row<20;row=row+1) begin
            if (row != 0) $fwrite(trace_fd,",");
            $fwrite(trace_fd,"[");
            for (col=0;col<10;col=col+1) begin
                if (col != 0) $fwrite(trace_fd,",");
                $fwrite(trace_fd,"%0d",trace_rows[row][4*col+:4]);
            end
            $fwrite(trace_fd,"]");
        end
        $fwrite(trace_fd, "],\"active\":%0d,\"piece_type\":%0d,\"rotation\":%0d,\"x\":%0d,\"y\":%0d,\"mask\":%0d,",
                active_valid,piece_type,piece_rotation,piece_x,piece_y,piece_mask);
        $fwrite(trace_fd, "\"score\":%0d,\"level\":%0d,\"total_lines\":%0d,\"next_type\":%0d,\"next_mask\":%0d,\"state\":%0d,\"cleared_rows\":%0d,\"events\":[",
                score,level,total_lines,next_type,trace_next_mask,game_state,trace_cleared);
        first_event = 1;
        for (event_id=0;event_id<10;event_id=event_id+1) if (trace_events[event_id]) begin
            if (!first_event) $fwrite(trace_fd,",");
            $fwrite(trace_fd,"\"%s\"",trace_name(event_id));
            first_event = 0;
        end
        $fdisplay(trace_fd,"]}");
        trace_frames = trace_frames + 1;
        trace_events = 0;
        trace_cleared = 0;
    end
endtask

task trace_close;
    begin
        $fdisplay(trace_fd,"{\"kind\":\"end\",\"frames\":%0d}",trace_frames);
        $fclose(trace_fd);
        trace_fd = 0;
    end
endtask
