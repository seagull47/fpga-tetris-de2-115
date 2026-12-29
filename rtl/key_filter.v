// 单键处理：两级同步 -> 10ms 消抖 -> 输出稳定电平与"按下"单周期脉冲
module key_filter #(
    parameter integer CNT_MAX = 250_000     // 10ms @ 25MHz
)(
    input  wire clk,
    input  wire rst_n,
    input  wire key_n,          // 原始按键，按下 = 0
    output wire key_down,       // 消抖后的电平，按下 = 1
    output wire press_pulse     // 按下瞬间的单周期脉冲
);
    // ---- 两级同步器 ----
    reg key_meta, key_sync;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            key_meta <= 1'b1;
            key_sync <= 1'b1;
        end else begin
            key_meta <= key_n;
            key_sync <= key_meta;
        end
    end

    // ---- 消抖：输入电平稳定 CNT_MAX 个周期后才认账 ----
    reg [17:0] cnt;
    reg        key_s1;          // 上一次采样值
    reg        key_down_r;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cnt        <= 18'd0;
            key_s1     <= 1'b1;
            key_down_r <= 1'b0;
        end else if (key_sync != key_s1) begin
            cnt    <= 18'd0;            // 抖动了，重新计时
            key_s1 <= key_sync;
        end else if (cnt != CNT_MAX) begin
            cnt <= cnt + 1'b1;
        end else begin
            key_down_r <= ~key_s1;      // 稳定够了，锁存
        end
    end

    reg key_down_d;
    always @(posedge clk or negedge rst_n)
        if (!rst_n) key_down_d <= 1'b0;
        else        key_down_d <= key_down_r;

    assign key_down    = key_down_r;
    assign press_pulse = key_down_r & ~key_down_d;
endmodule