module sys_reset #(
    parameter integer POR_CYCLES = 400_000
)(
    input  wire clk,
    input  wire key_rst_n,
    output wire rst_n
);
    // 关键：全部给初值，否则仿真里 X 会一路传下去
    reg [23:0] por_cnt  = 24'd0;
    reg        por_done = 1'b0;

    always @(posedge clk) begin
        if (!por_done) begin
            if (por_cnt == POR_CYCLES - 1) por_done <= 1'b1;
            else                           por_cnt  <= por_cnt + 1'b1;
        end
    end

    reg key_meta = 1'b1, key_sync = 1'b1;
    always @(posedge clk) begin
        key_meta <= key_rst_n;
        key_sync <= key_meta;
    end

    wire rst_req_n = por_done & key_sync;

    reg [1:0] rst_pipe = 2'b00;
    always @(posedge clk) rst_pipe <= {rst_pipe[0], rst_req_n};

    assign rst_n = rst_pipe[1];
endmodule