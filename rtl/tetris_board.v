`timescale 1ns/1ps
`default_nettype none

// Fixed cells only. One FSM owns all writes, one row per edge at most.
module tetris_board (
    input wire clk, rst,
    input wire lock_start,
    input wire signed [5:0] lock_x, lock_y,
    input wire [15:0] lock_mask,
    input wire [2:0] lock_type,
    output wire busy,
    output reg lock_done,
    input wire clear_start,
    output reg clear_done,
    output reg [4:0] cleared_count,
    input wire read_en,
    input wire [4:0] read_row,
    output reg [39:0] read_data
);
    localparam INIT = 3'd0, IDLE = 3'd1, SCAN = 3'd2, WRITE_CELL = 3'd3,
               COMPACT_READ = 3'd4, COMPACT_WRITE = 3'd5, ZERO_TOP = 3'd6;
    reg [2:0] state;
    reg [39:0] rows [0:19];
    reg [4:0] init_row;
    reg [3:0] cell_index;
    reg [15:0] saved_mask;
    reg [2:0] saved_type;
    reg signed [5:0] saved_x, saved_y;
    reg [39:0] staged_row;
    reg [4:0] source_row, target_row;
    wire signed [6:0] anchor_x = saved_x;
    wire signed [6:0] anchor_y = saved_y;
    wire signed [6:0] cell_x = anchor_x + $signed({5'b0, cell_index[1:0]});
    wire signed [6:0] cell_y = anchor_y + $signed({5'b0, cell_index[3:2]});
    wire cell_in_bounds = cell_x >= 7'sd0 && cell_x < 7'sd10
                       && cell_y >= 7'sd0 && cell_y < 7'sd20;
    wire scan_cell = state == SCAN && saved_mask[cell_index] && cell_in_bounds;
    wire staged_full;
    wire [9:0] occupied;
    genvar col;
    generate
        for (col = 0; col < 10; col = col + 1) begin : row_full
            assign occupied[col] = |staged_row[4*col +: 4];
        end
    endgenerate
    assign staged_full = &occupied;
    wire zero_row = state == INIT || state == ZERO_TOP;
    wire copy_row = state == COMPACT_WRITE && !staged_full && target_row != source_row;
    wire [4:0] row_address = zero_row ? init_row :
                             state == COMPACT_READ ? source_row :
                             state == COMPACT_WRITE ? target_row : cell_y[4:0];
    wire internal_read = scan_cell || state == COMPACT_READ;
    wire [4:0] read_address = internal_read ? row_address :
                              read_row < 5'd20 ? read_row : 5'd0;
    wire [39:0] selected_row = rows[read_address];
    reg [39:0] updated_row;
    assign busy = state != IDLE;

    always @* begin
        updated_row = staged_row;
        if (state == WRITE_CELL)
            updated_row[4*cell_x[3:0] +: 4] = {1'b0,saved_type};
    end

    always @(posedge clk) begin
        if (rst) begin
            state <= INIT;
            init_row <= 0;
            cell_index <= 0;
            saved_mask <= 0;
            saved_type <= 0;
            saved_x <= 0;
            saved_y <= 0;
            staged_row <= 0;
            source_row <= 0;
            target_row <= 0;
            read_data <= 0;
            lock_done <= 0;
            clear_done <= 0;
            cleared_count <= 0;
        end else begin
            lock_done <= 0;
            clear_done <= 0;
            if (zero_row || state == WRITE_CELL || copy_row)
                rows[row_address] <= zero_row ? 40'd0 : updated_row;

            // Share the registered read path between locking and the probe.
            if (internal_read)
                staged_row <= selected_row;
            else if (state == IDLE && read_en)
                read_data <= read_row < 5'd20 ? selected_row : 40'd0;

            case (state)
                INIT: if (init_row == 5'd19) state <= IDLE;
                      else init_row <= init_row + 5'd1;
                IDLE: if (lock_start && lock_type != 0) begin
                    saved_mask <= lock_mask;
                    saved_type <= lock_type;
                    saved_x <= lock_x;
                    saved_y <= lock_y;
                    cell_index <= 0;
                    state <= SCAN;
                end else if (clear_start) begin
                    source_row <= 5'd19;
                    target_row <= 5'd19;
                    cleared_count <= 0;
                    state <= COMPACT_READ;
                end
                SCAN, WRITE_CELL: begin
                    if (scan_cell) begin
                        state <= WRITE_CELL;
                    end else if (cell_index == 4'd15) begin
                        lock_done <= 1;
                        state <= IDLE;
                    end else begin
                        cell_index <= cell_index + 4'd1;
                        state <= SCAN;
                    end
                end
                COMPACT_READ: state <= COMPACT_WRITE;
                COMPACT_WRITE: begin
                    if (staged_full)
                        cleared_count <= cleared_count + 5'd1;
                    else if (target_row != 0)
                        target_row <= target_row - 5'd1;

                    if (source_row != 0) begin
                        source_row <= source_row - 5'd1;
                        state <= COMPACT_READ;
                    end else if (staged_full || cleared_count != 0) begin
                        init_row <= 0;
                        state <= ZERO_TOP;
                    end else begin
                        clear_done <= 1;
                        state <= IDLE;
                    end
                end
                ZERO_TOP: if (init_row + 5'd1 == cleared_count) begin
                    clear_done <= 1;
                    state <= IDLE;
                end else init_row <= init_row + 5'd1;
                default: state <= INIT;
            endcase
        end
    end
endmodule

`default_nettype wire
