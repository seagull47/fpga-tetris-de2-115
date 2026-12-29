// HNU board, 25 MHz. Keep real key events until the core accepts them.
module controls #(
    parameter DB_CNT=250000, REP_DELAY=3750000, REP_PERIOD=1500000,
    parameter TIMEBASE=25000000
)(
    input wire clk, rst_n,
    input wire [2:0] key_n,
    input wire [3:0] dir_n, // [0] up, [1] down, [2] left, [3] right
    input wire [4:0] sw, input wire bars,
    input wire ready, active, paused, over,
    output wire left, right, rotate, fall, pause, restart, color_bars,
    output reg overflow
);
    // Active-low keys and active-high switches share the synchronizer/filter.
    wire [12:0] raw_n = {~bars, ~sw, dir_n, key_n};
    wire [12:0] stable, press;
    genvar i;
    generate for(i=0;i<13;i=i+1) begin : filters
        key_filter #(.CNT_MAX(DB_CNT)) f(
            .clk(clk), .rst_n(rst_n), .key_n(raw_n[i]),
            .key_down(stable[i]), .press_pulse(press[i]));
    end endgenerate
    assign color_bars = stable[12];
    assign restart = press[10];
    wire want_pause = stable[9];
    assign pause = ready && (want_pause != paused);
    wire stop_play = !rst_n || restart || !active || paused || want_pause || over;

    wire L, R;
    key_repeat #(REP_DELAY, REP_PERIOD) l_key(
        clk, rst_n, stable[0] || stable[5], L);
    key_repeat #(REP_DELAY, REP_PERIOD) r_key(
        clk, rst_n, stable[1] || stable[6], R);
    wire turn = press[2] || press[3];
    wire fast = stable[11] || stable[4];
    wire tick;
    tick_gen #(.CLK_FREQ(TIMEBASE)) timer(
        .clk(clk), .rst_n(rst_n), .speed_sel(stable[8:7]), .fast_fall(fast),
        .gravity_tick(tick), .tick_1ms());

    // One adjustment per event. Opposite directions cancel; horizontal
    // wins over rotation, as in piece_motion. Gravity can share a transaction.
    wire [1:0] op = (L ^ R) ? (L ? 2'd1 : 2'd2) : turn ? 2'd3 : 2'd0;
    reg [1:0] queue [0:7];
    reg [2:0] head, tail;
    reg [3:0] count;
    reg pending_fall;
    wire take = !stop_play && ready && count!=0;
    wire put = !stop_play && op!=0 && (count<8 || take);
    wire [1:0] first = queue[head];
    assign left   = take && first==1;
    assign right  = take && first==2;
    assign rotate = take && first==3;
    assign fall   = !stop_play && ready && pending_fall;

    always @(posedge clk) begin
        if(stop_play) begin
            head<=0; tail<=0; count<=0; pending_fall<=0;
        end else begin
            pending_fall <= tick || (pending_fall && !fall);
            if(put) begin queue[tail]<=op; tail<=tail+1'b1; end
            if(take) head<=head+1'b1;
            case ({put,take})
                2'b10: count<=count+1'b1;
                2'b01: count<=count-1'b1;
                default: count<=count;
            endcase
        end
        if(!rst_n || restart) overflow<=0;
        else if(!stop_play && op!=0 && !put) overflow<=1;
    end
endmodule

// Immediate first tap, then exactly DELAY and PERIOD clock intervals.
module key_repeat #(parameter DELAY=3750000, PERIOD=1500000)(
    input wire clk, rst_n, held, output wire fire
);
    localparam [21:0] FIRST=DELAY[21:0]-22'd1, AGAIN=PERIOD[21:0]-22'd1;
    reg [21:0] remaining;
    reg repeating;
    assign fire = held && remaining==0;
    always @(posedge clk) begin
        if(!rst_n || !held) begin remaining<=0; repeating<=0; end
        else if(fire) begin
            remaining <= repeating ? AGAIN : FIRST;
            repeating <= 1;
        end else remaining <= remaining-1'b1;
    end
endmodule


