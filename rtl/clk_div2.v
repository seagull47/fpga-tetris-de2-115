module clk_div2 (
    input  wire clk_in,
    input  wire rst_n,
    output reg  clk_out
);
    // 关键：必须给初值。否则仿真里 ~X = X，分频器永远不出时钟
    initial clk_out = 1'b0;

    always @(posedge clk_in or negedge rst_n)
        if (!rst_n) clk_out <= 1'b0;
        else        clk_out <= ~clk_out;
endmodule