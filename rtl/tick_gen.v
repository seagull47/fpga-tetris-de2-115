// 时基发生器：产生 1ms 使能和"重力节拍"使能
// 注意：这里用的是"时钟使能"，不是分频出来的新时钟（避免多时钟域）
module tick_gen #(
    parameter integer CLK_FREQ = 25_000_000
)(
    input  wire clk,
    input  wire rst_n,
    input  wire [1:0] speed_sel,    // SW[1:0]：速度档
    input  wire fast_fall,          // SW[4]：软降加速
    output wire gravity_tick,       // 单周期脉冲：下落一格
    output wire tick_1ms
);
    localparam integer DIV_1MS = CLK_FREQ / 1000 - 1;   // 24999

    // ---- 1ms 使能 ----
    reg [14:0] div_cnt;
    reg        ms_pulse;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            div_cnt  <= 15'd0;
            ms_pulse <= 1'b0;
        end else if (div_cnt == DIV_1MS) begin
            div_cnt  <= 15'd0;
            ms_pulse <= 1'b1;
        end else begin
            div_cnt  <= div_cnt + 1'b1;
            ms_pulse <= 1'b0;
        end
    end

    // ---- 下落周期（毫秒） ----
    reg [15:0] period_ms;
    always @* begin
        case (speed_sel)
            2'd0:    period_ms = 16'd800;
            2'd1:    period_ms = 16'd500;
            2'd2:    period_ms = 16'd300;
            default: period_ms = 16'd150;
        endcase
        if (fast_fall) period_ms = 16'd40;     // 软降
    end

    // ---- 重力节拍 ----
    reg [15:0] ms_cnt;
    reg        grav_r;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ms_cnt <= 16'd0;
            grav_r <= 1'b0;
        end else begin
            grav_r <= 1'b0;
            if (ms_pulse) begin
                if (ms_cnt + 1'b1 >= period_ms) begin
                    ms_cnt <= 16'd0;
                    grav_r <= 1'b1;
                end else begin
                    ms_cnt <= ms_cnt + 1'b1;
                end
            end
        end
    end

    assign gravity_tick = grav_r;
    assign tick_1ms     = ms_pulse;
endmodule