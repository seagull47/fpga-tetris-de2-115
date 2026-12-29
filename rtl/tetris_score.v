`timescale 1ns/1ps
`default_nettype none

module tetris_score (
    input wire clk, rst, commit_lines,
    input wire [4:0] cleared_count,
    output reg [31:0] score,
    output reg [15:0] total_lines,
    output reg [7:0] level
);
    reg [9:0] base_points;
    reg [3:0] level_progress;
    wire [4:0] progress_next = {1'b0,level_progress} + cleared_count;
    wire [17:0] points = base_points * level;
    wire [32:0] score_next = {1'b0,score} + {15'd0,points};
    wire [16:0] lines_next = {1'b0,total_lines} + {12'd0,cleared_count};

    always @* begin
        case (cleared_count)
            5'd1: base_points = 10'd100;
            5'd2: base_points = 10'd300;
            5'd3: base_points = 10'd500;
            5'd4: base_points = 10'd800;
            default: base_points = 0;
        endcase
    end

    always @(posedge clk) begin
        if (rst) begin
            score <= 0;
            total_lines <= 0;
            level <= 8'd1;
            level_progress <= 0;
        end else if (commit_lines && cleared_count >= 5'd1 && cleared_count <= 5'd4) begin
            score <= score_next[32] ? 32'hFFFFFFFF : score_next[31:0];
            total_lines <= lines_next[16] ? 16'hFFFF : lines_next[15:0];
            if (progress_next >= 5'd10) begin
                level_progress <= progress_next[3:0] - 4'd10;
                if (level != 8'hFF)
                    level <= level + 8'd1;
            end else begin
                level_progress <= progress_next[3:0];
            end
        end
    end
endmodule

`default_nettype wire
