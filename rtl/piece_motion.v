`timescale 1ns/1ps
`default_nettype none

// One transaction checks an adjustment, then an optional downward step.
// The board supplies one registered row per read request.
module piece_motion (
    input wire clk, rst, start, spawn,
    input wire left, right, rotate, down,
    input wire [2:0] piece_type,
    input wire signed [5:0] x, y,
    input wire [1:0] rotation,
    output wire read_en,
    output wire [4:0] read_row,
    input wire [39:0] read_data,
    output reg signed [5:0] result_x, result_y,
    output reg [1:0] result_rotation,
    output reg blocked, done
);
    localparam IDLE = 2'd0, SCAN = 2'd1, SAMPLE = 2'd2, REPORT = 2'd3;
    localparam ADJUST = 2'd0, DOWN = 2'd1, SPAWN = 2'd2;
    reg [1:0] state, check_kind, candidate_rotation;
    reg [2:0] candidate_type;
    reg signed [6:0] candidate_x, candidate_y;
    reg [3:0] cell_index;
    reg try_down, hit;
    wire [15:0] mask;
    wire signed [6:0] cell_x = candidate_x + $signed({5'b0, cell_index[1:0]});
    wire signed [6:0] cell_y = candidate_y + $signed({5'b0, cell_index[3:2]});
    wire inside_board = cell_x >= 7'sd0 && cell_x < 7'sd10
                     && cell_y >= 7'sd0 && cell_y < 7'sd20;
    wire signed [6:0] accepted_x = result_x;
    wire signed [6:0] accepted_y = result_y;
    wire signed [6:0] current_x = x;
    wire signed [6:0] current_y = y;
    wire signed [5:0] spawn_x = piece_type == 3'd2 ? 6'sd4 : 6'sd3;

    piece_rom shape (.piece_type(candidate_type), .rotation(candidate_rotation), .piece_mask(mask));
    assign read_en = state == SCAN && mask[cell_index] && inside_board;
    assign read_row = read_en ? cell_y[4:0] : 5'd0;

    always @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
            check_kind <= ADJUST;
            candidate_type <= 0;
            candidate_rotation <= 0;
            candidate_x <= 0;
            candidate_y <= 0;
            result_x <= 0;
            result_y <= 0;
            result_rotation <= 0;
            cell_index <= 0;
            try_down <= 0;
            hit <= 0;
            blocked <= 0;
            done <= 0;
        end else begin
            done <= 0;
            case (state)
                IDLE: if (start) begin
                    candidate_type <= piece_type;
                    result_x <= spawn ? spawn_x : x;
                    result_y <= spawn ? 6'sd0 : y;
                    result_rotation <= spawn ? 2'd0 : rotation;
                    candidate_x <= current_x;
                    candidate_y <= current_y;
                    candidate_rotation <= rotation;
                    try_down <= down;
                    hit <= 0;
                    blocked <= 0;
                    cell_index <= 0;
                    state <= SCAN;
                    if (spawn) begin
                        check_kind <= SPAWN;
                        candidate_x <= spawn_x;
                        candidate_y <= 0;
                        candidate_rotation <= 0;
                    end else if (left != right) begin
                        check_kind <= ADJUST;
                        candidate_x <= left ? current_x - 7'sd1 : current_x + 7'sd1;
                    end else if (rotate) begin
                        check_kind <= ADJUST;
                        candidate_rotation <= rotation + 2'd1;
                    end else if (down) begin
                        check_kind <= DOWN;
                        candidate_y <= current_y + 7'sd1;
                    end else begin
                        check_kind <= ADJUST;
                        state <= REPORT;
                    end
                end
                SCAN: begin
                    if (mask == 0 || (mask[cell_index] && !inside_board)) begin
                        hit <= 1;
                        state <= REPORT;
                    end else if (read_en) begin
                        state <= SAMPLE;
                    end else if (cell_index == 4'd15) begin
                        state <= REPORT;
                    end else begin
                        cell_index <= cell_index + 4'd1;
                    end
                end
                SAMPLE: begin
                    // SCAN only enters SAMPLE after proving both coordinates valid.
                    if (read_data[4*cell_x[3:0] +: 4] != 0) begin
                        hit <= 1;
                        state <= REPORT;
                    end else if (cell_index == 4'd15) begin
                        state <= REPORT;
                    end else begin
                        cell_index <= cell_index + 4'd1;
                        state <= SCAN;
                    end
                end
                REPORT: begin
                    if (!hit) begin
                        result_x <= candidate_x[5:0];
                        result_y <= candidate_y[5:0];
                        result_rotation <= candidate_rotation;
                    end
                    if (check_kind == ADJUST && try_down) begin
                        // The drop checks the accepted adjustment, or the old pose.
                        if (hit) begin
                            candidate_x <= accepted_x;
                            candidate_y <= accepted_y + 7'sd1;
                            candidate_rotation <= result_rotation;
                        end else begin
                            candidate_y <= candidate_y + 7'sd1;
                        end
                        check_kind <= DOWN;
                        cell_index <= 0;
                        hit <= 0;
                        state <= SCAN;
                    end else begin
                        blocked <= hit && check_kind != ADJUST;
                        done <= 1;
                        state <= IDLE;
                    end
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule

`default_nettype wire
