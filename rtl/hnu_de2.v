// Terasic DE2-115, EP4CE115F29C7. JP7 must be at 2.5 V.
module hnu_de2 #(
    parameter POR_CYCLES=400000, DB_CNT=250000,
    parameter REP_DELAY=3750000, REP_PERIOD=1500000, TIMEBASE=25000000
)(
    input wire CLOCK_50, input wire [3:0] KEY,
    input wire [4:0] SW, input wire SW17,
    output wire [3:0] LEDG,
    output wire [7:0] VGA_R,VGA_G,VGA_B,
    output wire VGA_CLK,VGA_HS,VGA_VS,VGA_BLANK_N,VGA_SYNC_N
);
    wire [15:0] rgb;
    game_system #(POR_CYCLES,DB_CNT,REP_DELAY,REP_PERIOD,TIMEBASE) system_i(
        .CLOCK_50(CLOCK_50), .RESET_N(KEY[0]), .KEY_N(KEY[3:1]),
        .DIR_N(4'b1111), .SW(SW), .BARS(SW17), .LED(LEDG),
        .VGA_D(rgb), .VGA_HS(VGA_HS), .VGA_VS(VGA_VS),
        .VGA_CLK(VGA_CLK), .VGA_BLANK_N(VGA_BLANK_N));
    // Replicate high bits to reproduce the same palette on the 8-bit DAC.
    assign VGA_R={rgb[15:11],rgb[15:13]};
    assign VGA_G={rgb[10:5],rgb[10:9]};
    assign VGA_B={rgb[4:0],rgb[4:2]};
    assign VGA_SYNC_N=1'b0;
endmodule
