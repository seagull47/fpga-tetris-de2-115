// One bit of double-dabble per clock during the vertical blank.
// No combinational chain of 32 iterations.
module decimal_digits #(parameter WIDTH=32, DIGITS=10)(
    input wire clk, reset, start,
    input wire [WIDTH-1:0] value,
    output reg [DIGITS*4-1:0] bcd,
    output wire busy
);
    reg [WIDTH-1:0] binary;
    reg [5:0] remaining;
    assign busy = remaining!=0;
    integer i;
    reg [DIGITS*4-1:0] corrected;
    always @* begin
        corrected = bcd;
        for(i=0;i<DIGITS;i=i+1)
            if(bcd[i*4+:4]>=5) corrected[i*4+:4]=bcd[i*4+:4]+4'd3;
    end
    always @(posedge clk) begin
        if(reset) begin remaining<=0; binary<=0; bcd<=0; end
        else if(start) begin remaining<=WIDTH[5:0]; binary<=value; bcd<=0; end
        else if(busy) begin
            bcd<={corrected[DIGITS*4-2:0], binary[WIDTH-1]};
            binary<=binary<<1;
            remaining<=remaining-1'b1;
        end
    end
endmodule

