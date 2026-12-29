module vga_timing (
    input wire clk, reset,
    output wire pixel_clock,
    output reg [9:0] x, y,
    output wire active, hsync, vsync, frame_end
);
    wire clk25 = clk;
    assign pixel_clock = ~clk25;
    assign frame_end = x == 799 && y == 524;
    assign active = x < 640 && y < 480;
    assign hsync = !(x >= 656 && x < 752);
    assign vsync = !(y >= 490 && y < 492);

    always @(posedge clk25) begin
        if (reset) begin
            x <= 0;
            y <= 0;
        end else if (x == 799) begin
            x <= 0;
            y <= y == 524 ? 10'd0 : y + 1'b1;
        end else begin
            x <= x + 1'b1;
        end
    end
endmodule
