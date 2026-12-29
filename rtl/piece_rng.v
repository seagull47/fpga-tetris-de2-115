`timescale 1ns/1ps
`default_nettype none

// Advance once per successful spawn. The all-zero seed is replaced by 1.
module piece_rng #(
    parameter [7:0] SEED = 8'hA5
) (
    input wire clk, rst, advance,
    output wire [2:0] next_type
);
    reg [7:0] state;
    wire feedback = state[7] ^ state[5] ^ state[4] ^ state[3];
    assign next_type = state[2:0] == 0 ? 3'd7 : state[2:0];

    always @(posedge clk)
        if (rst)
            state <= SEED == 0 ? 8'd1 : SEED;
        else if (advance)
            state <= {state[6:0],feedback};
endmodule

`default_nettype wire
