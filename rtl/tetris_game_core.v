`timescale 1ns/1ps
`default_nettype none

module tetris_game_core #(
    parameter [7:0] RNG_SEED = 8'hA5
) (
    input wire clk, rst,
    input wire left, right, rotate, fall_tick, soft_drop, pause, restart,
    output wire event_ready, busy, game_over,
    output reg paused,
    output wire [2:0] game_state,
    output reg active_valid,
    output reg [2:0] piece_type,
    output reg [1:0] piece_rotation,
    output reg signed [5:0] piece_x, piece_y,
    output wire [15:0] piece_mask,
    output wire [2:0] next_type,
    output reg landed, spawned,
    output wire lock_done, clear_done,
    output wire [4:0] cleared_count,
    output wire [31:0] score,
    output wire [15:0] total_lines,
    output wire [7:0] level,
    input wire snapshot_req,
    output wire snapshot_ready,
    output reg snapshot_valid,
    output reg [4:0] snapshot_row,
    output wire [39:0] snapshot_data,
    output wire snapshot_done
);
    localparam BOOT = 4'd0, SPAWN_START = 4'd1, SPAWN_WAIT = 4'd2,
               PLAY = 4'd3, MOVE_WAIT = 4'd4, LOCK_START = 4'd5,
               LOCK_WAIT = 4'd6, CLEAR_START = 4'd7, CLEAR_WAIT = 4'd8,
               END_GAME = 4'd9;
    reg [3:0] state;
    wire reset_game = rst || restart;
    wire down = fall_tick || soft_drop;
    wire spawn_request = state == SPAWN_START;
    wire move_request = event_ready && !pause && !paused && (left || right || rotate || down);
    wire motion_done, motion_blocked;
    wire signed [5:0] motion_x, motion_y;
    wire [1:0] motion_rotation;
    wire board_busy, motion_read_en;
    wire [4:0] motion_read_row;
    wire [39:0] board_read_data;
    wire spawn_accepted = state == SPAWN_WAIT && motion_done && !motion_blocked;
    reg snapshot_active;
    reg [4:0] snapshot_next_row;
    wire snapshot_accept = snapshot_req && snapshot_ready;
    wire snapshot_read = snapshot_active && snapshot_next_row < 5'd20;

    assign game_over = state == END_GAME;
    assign snapshot_ready = (state == PLAY || game_over) && !snapshot_active && !reset_game;
    assign snapshot_data = board_read_data;
    assign snapshot_done = snapshot_valid && snapshot_row == 5'd19;
    assign event_ready = state == PLAY && !reset_game && !snapshot_active && !snapshot_accept;
    assign busy = snapshot_active || (state != PLAY && !game_over);
    // 0 = initializing, 1 = playing, 2 = processing, 3 = paused, 4 = ended.
    assign game_state = game_over ? 3'd4 : paused ? 3'd3 :
                        state == PLAY ? 3'd1 : state == BOOT ? 3'd0 : 3'd2;

    piece_rng #(.SEED(RNG_SEED)) generator (
        .clk(clk), .rst(reset_game), .advance(spawn_accepted), .next_type(next_type)
    );
    piece_rom active_shape (
        .piece_type(piece_type), .rotation(piece_rotation), .piece_mask(piece_mask)
    );
    piece_motion motion (
        .clk(clk), .rst(reset_game), .start(spawn_request || move_request), .spawn(spawn_request),
        .left(left), .right(right), .rotate(rotate), .down(down),
        .piece_type(spawn_request ? next_type : piece_type),
        .x(piece_x), .y(piece_y), .rotation(piece_rotation),
        .read_en(motion_read_en), .read_row(motion_read_row), .read_data(board_read_data),
        .result_x(motion_x), .result_y(motion_y), .result_rotation(motion_rotation),
        .blocked(motion_blocked), .done(motion_done)
    );
    tetris_board board (
        .clk(clk), .rst(reset_game), .lock_start(state == LOCK_START),
        .lock_x(piece_x), .lock_y(piece_y), .lock_mask(piece_mask), .lock_type(piece_type),
        .busy(board_busy), .lock_done(lock_done), .clear_start(state == CLEAR_START),
        .clear_done(clear_done), .cleared_count(cleared_count),
        .read_en(motion_read_en || snapshot_read),
        .read_row(snapshot_active ? snapshot_next_row : motion_read_row),
        .read_data(board_read_data)
    );
    tetris_score tally (
        .clk(clk), .rst(reset_game), .commit_lines(clear_done), .cleared_count(cleared_count),
        .score(score), .total_lines(total_lines), .level(level)
    );

    always @(posedge clk) begin
        if (reset_game) begin
            state <= BOOT;
            paused <= 0;
            active_valid <= 0;
            piece_type <= 0;
            piece_rotation <= 0;
            piece_x <= 0;
            piece_y <= 0;
            landed <= 0;
            spawned <= 0;
        end else begin
            landed <= 0;
            spawned <= 0;
            case (state)
                BOOT: if (!board_busy) state <= SPAWN_START;
                SPAWN_START: state <= SPAWN_WAIT;
                SPAWN_WAIT: if (motion_done) begin
                    if (motion_blocked) begin
                        state <= END_GAME;
                    end else begin
                        piece_type <= next_type;
                        piece_rotation <= motion_rotation;
                        piece_x <= motion_x;
                        piece_y <= motion_y;
                        active_valid <= 1;
                        spawned <= 1;
                        state <= PLAY;
                    end
                end
                PLAY: if (event_ready && pause) paused <= !paused;
                      else if (move_request) state <= MOVE_WAIT;
                MOVE_WAIT: if (motion_done) begin
                    piece_rotation <= motion_rotation;
                    piece_x <= motion_x;
                    piece_y <= motion_y;
                    if (motion_blocked) begin
                        landed <= 1;
                        active_valid <= 0;
                        state <= LOCK_START;
                    end else begin
                        state <= PLAY;
                    end
                end
                LOCK_START: state <= LOCK_WAIT;
                LOCK_WAIT: if (lock_done) state <= CLEAR_START;
                CLEAR_START: state <= CLEAR_WAIT;
                CLEAR_WAIT: if (clear_done) state <= SPAWN_START;
                END_GAME: ;
                default: state <= BOOT;
            endcase
        end
    end

    always @(posedge clk) begin
        if (reset_game) begin
            snapshot_active <= 0;
            snapshot_next_row <= 0;
            snapshot_valid <= 0;
            snapshot_row <= 0;
        end else begin
            snapshot_valid <= snapshot_read;
            if (snapshot_accept) begin
                snapshot_active <= 1;
                snapshot_next_row <= 0;
            end else if (snapshot_read) begin
                snapshot_row <= snapshot_next_row;
                snapshot_next_row <= snapshot_next_row + 5'd1;
            end else if (snapshot_done) begin
                snapshot_active <= 0;
            end
        end
    end
endmodule

`default_nettype wire
