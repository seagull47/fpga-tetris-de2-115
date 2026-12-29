// Receive into the hidden half of a synchronous 64x30 RAM.
// At frame_end swap banks AND metadata together, or keep the entire old frame.
module snapshot_display(
    input wire clk, reset, restart, blank_start, frame_end,
    output reg req, input wire ready, valid, done,
    input wire [4:0] row, input wire [39:0] data,
    input wire [2:0] piece, next_piece,
    input wire signed [5:0] px, py, input wire [15:0] mask,
    input wire [31:0] score, input wire [15:0] lines,
    input wire [7:0] level, input wire paused, over,
    input wire [4:0] scan_row, output wire [29:0] cells,
    output reg [2:0] show_piece, show_next,
    output reg signed [5:0] show_x, show_y, output reg [15:0] show_mask,
    output reg [39:0] show_score, output reg [19:0] show_lines,
    output reg [11:0] show_level, output reg show_pause, show_over,
    output reg published
);
    reg front, receiving, complete, initialized;
    reg [4:0] expected;
    reg [35:0] pose;
    wire accept = req && ready && !restart && !reset;
    wire [39:0] b_score;
    wire [19:0] b_lines;
    wire [11:0] b_level;
    wire bs, bl, bv;
    wire abort_transfer = reset || restart;
    decimal_digits #(32,10) points(clk,abort_transfer,accept,score,b_score,bs);
    decimal_digits #(16,5) cleared(clk,abort_transfer,accept,lines,b_lines,bl);
    decimal_digits #(8,3) rank_digits(clk,abort_transfer,accept,level,b_level,bv);

    wire [29:0] packed_row;
    genvar i;
    generate for(i=0;i<10;i=i+1) begin : pack
        assign packed_row[3*i+:3]=data[4*i+:3];
    end endgenerate
    wire row_ok = row==expected && row<20 && (done==(row==19));
    (* ramstyle = "M9K" *) reg [29:0] banks [0:63];
    reg [29:0] read_row;
    always @(posedge clk) begin
        if(!abort_transfer && receiving && valid && row_ok)
            banks[{~front,row}]<=packed_row;
        read_row<=banks[{front,scan_row}];
    end
    assign cells = initialized ? read_row : 30'd0;

    always @(posedge clk) begin
        published<=0;
        if(reset) begin
            req<=0; front<=0; initialized<=0; expected<=0;
            receiving<=0; complete<=0; pose<=0;
            {show_piece,show_next,show_x,show_y,show_mask,show_pause,show_over}<=0;
            show_score<=0; show_lines<=0; show_level<=0;
        end else if(restart) begin
            // The core cancels in-flight requests on restart. Retain the old
            // front until a new valid frame, including during active scan.
            req<=0; receiving<=0; complete<=0; expected<=0;
        end else if(frame_end) begin
            if(complete && !bs && !bl && !bv) begin
                front<=~front; initialized<=1; published<=1;
                {show_piece,show_next,show_x,show_y,show_mask,show_pause,show_over}<=pose;
                show_score<=b_score; show_lines<=b_lines; show_level<=b_level;
            end
            req<=0; complete<=0; receiving<=0;
        end else if(blank_start) begin
            req<=1; complete<=0; receiving<=0; expected<=0;
        end else if(accept) begin
            // The same edge also blocks the core's movement interface.
            req<=0; receiving<=1; expected<=0;
            pose<={piece,next_piece,px,py,mask,paused,over};
        end else if(receiving && valid) begin
            if(!row_ok) begin receiving<=0; complete<=0; end
            else if(done) begin receiving<=0; complete<=1; end
            else expected<=expected+1'b1;
        end
    end
endmodule
