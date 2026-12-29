// Common game engine. 50 MHz -> single 25 MHz system domain.
module game_system #(
    parameter POR_CYCLES=400000, DB_CNT=250000,
    parameter REP_DELAY=3750000, REP_PERIOD=1500000, TIMEBASE=25000000
)(
    input wire CLOCK_50, RESET_N,
    input wire [2:0] KEY_N, input wire [3:0] DIR_N,
    input wire [4:0] SW, input wire BARS,
    output wire [3:0] LED, output reg [15:0] VGA_D,
    output reg VGA_HS, VGA_VS, VGA_BLANK_N,
    output wire VGA_CLK
);
    wire clk, rst_n;
    // DAC samples on the opposite edge to the registered data.
    assign VGA_CLK = ~clk;
    wire reset = !rst_n;
    clk_div2 u_div(CLOCK_50,1'b1,clk);
    sys_reset #(.POR_CYCLES(POR_CYCLES)) u_rst(clk,RESET_N,rst_n);

    wire event_ready, active, paused, over, left, right, rotate, fall, pause;
    wire restart, color_bars, overflow;
    controls #(DB_CNT,REP_DELAY,REP_PERIOD,TIMEBASE) keys(
        .clk(clk), .rst_n(rst_n), .key_n(KEY_N), .dir_n(DIR_N), .sw(SW),
        .bars(BARS), .ready(event_ready), .active(active), .paused(paused),
        .over(over), .left(left), .right(right), .rotate(rotate), .fall(fall),
        .pause(pause), .restart(restart), .color_bars(color_bars), .overflow(overflow));

    wire [2:0] piece, next_piece;
    wire signed [5:0] px, py;
    wire [15:0] mask, lines;
    wire [31:0] score;
    wire [7:0] level;
    wire req, ready, valid, done;
    wire [4:0] row;
    wire [39:0] data;
    tetris_game_core game(
        .clk(clk), .rst(reset), .left(left), .right(right), .rotate(rotate),
        .fall_tick(fall), .soft_drop(1'b0), .pause(pause), .restart(restart),
        .busy(),.game_state(),.piece_rotation(),.landed(),.spawned(),
        .lock_done(),.clear_done(),.cleared_count(),
        .event_ready(event_ready), .active_valid(active), .paused(paused),
        .game_over(over), .piece_type(piece), .piece_x(px), .piece_y(py),
        .piece_mask(mask), .next_type(next_piece), .score(score),
        .total_lines(lines), .level(level), .snapshot_req(req),
        .snapshot_ready(ready), .snapshot_valid(valid), .snapshot_done(done),
        .snapshot_row(row), .snapshot_data(data));

    wire [9:0] x,y;
    wire visible, hs, vs, frame_end;
    vga_timing timing(.clk(clk),.reset(reset),.pixel_clock(),.x(x),.y(y),.active(visible),
        .hsync(hs),.vsync(vs),.frame_end(frame_end));
    wire blank_start = (x==0 && y==480);
    wire [4:0] scan_row = (y>=80 && y<400) ? y[8:4]-5'd5 : 5'd0;
    wire [29:0] cells;
    wire [2:0] shown, preview;
    wire signed [5:0] origin_x, origin_y;
    wire [15:0] shape;
    wire [39:0] points;
    wire [19:0] clears;
    wire [11:0] stage_num;
    wire frozen, ended, published;
    snapshot_display display(
        .clk(clk),.reset(reset),.restart(restart),.blank_start(blank_start),
        .frame_end(frame_end),.req(req),.ready(ready),.valid(valid),.done(done),
        .row(row),.data(data),.piece(piece),.next_piece(next_piece),.px(px),.py(py),
        .mask(active ? mask : 16'd0),.score(score),.lines(lines),.level(level),
        .paused(paused),.over(over),.scan_row(scan_row),.cells(cells),
        .show_piece(shown),.show_next(preview),.show_x(origin_x),.show_y(origin_y),
        .show_mask(shape),.show_score(points),.show_lines(clears),
        .show_level(stage_num),.show_pause(frozen),.show_over(ended),.published(published));

    // Delay coordinates and both syncs by the RAM read latency.
    reg [9:0] x1,y1;
    reg hs1,vs1,vis1,bars1;
    wire [15:0] color;
    hud renderer(x1,y1,bars1,cells,origin_x,origin_y,shape,shown,preview,
                 points,clears,stage_num,frozen,ended,color);
    always @(posedge clk) begin
        if(reset) begin
            hs1<=1; vs1<=1; vis1<=0; bars1<=0; x1<=0; y1<=0;
            VGA_BLANK_N<=0; VGA_HS<=1; VGA_VS<=1; VGA_D<=0;
        end else begin
            x1<=x; y1<=y; hs1<=hs; vs1<=vs; vis1<=visible;
            if(frame_end) bars1<=color_bars;
            VGA_BLANK_N<=vis1; VGA_HS<=hs1; VGA_VS<=vs1;
            VGA_D<=vis1 ? color : 16'd0;
        end
    end

    // A heartbeat counts only successfully published frames. Solid LED3
    // after input overflow until restart; a stalled heartbeat flags video.
    reg [5:0] frames;
    always @(posedge clk)
        if(reset || restart) frames<=0;
        else if(published) frames<=frames+1'b1;
    assign LED={overflow || frames[5],over,paused,rst_n};
endmodule

