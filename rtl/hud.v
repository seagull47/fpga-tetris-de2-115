// RGB565. Directly use the game's type numbers throughout the display.
module hud(
    input wire [9:0] x,y, input wire bars, input wire [29:0] cells,
    input wire signed [5:0] px,py, input wire [15:0] mask,
    input wire [2:0] kind,next_kind, input wire [39:0] score,
    input wire [19:0] lines, input wire [11:0] level,
    input wire paused,over, output reg [15:0] rgb
);
    localparam BG=16'h0864, PANEL=16'h10e7, GRID=16'h1929, EDGE=16'h2a0c,
               TEXT=16'hefbf, MUTED=16'h8d77, MINT=16'h46fa;
    function [15:0] paint;
        input [2:0] id;
        case(id)
            1: paint=16'h2eff; 2: paint=16'hfeca; 3: paint=16'hbb9f;
            4: paint=16'h5f31; 5: paint=16'hf30e; 6: paint=16'h447f;
            7: paint=16'hfc86; default: paint=PANEL;
        endcase
    endfunction

    wire board = x>=128 && x<288 && y>=80 && y<400;
    wire [3:0] col=board ? x[7:4]-4'd8 : 4'd0;
    wire [4:0] row=y[8:4]-5'd5;
    wire signed [6:0] dx=$signed({3'b0,col})-px;
    wire signed [6:0] dy=$signed({2'b0,row})-py;
    wire hit=dx>=0 && dx<4 && dy>=0 && dy<4 && mask[{dy[1:0],dx[1:0]}];
    wire [2:0] id=hit ? kind : cells[3*col+:3];
    wire [15:0] next_shape;
    piece_rom preview(.piece_type(next_kind),.rotation(2'd0),.piece_mask(next_shape));
    // Center 2-, 3- and 4-cell previews in the right card.
    wire [9:0] nx=x-(next_kind==2 ? 10'd416 : next_kind==1 ? 10'd400 : 10'd408);
    wire [9:0] ny=y-(next_kind==1 ? 10'd192 : 10'd200);
    wire icon=nx<64 && ny<64 && next_shape[{ny[5:4],nx[5:4]}];
    wire [15:0] fill=paint(board ? id : next_kind);
    wire [3:0] u=board ? x[3:0] : nx[3:0];
    wire [3:0] v=board ? y[3:0] : ny[3:0];
    wire [15:0] tile=(u==0 || v==0) ? BG :
        (v==1 || u==1) ? (fill | 16'h8410) :
        (v>=14 || u==15) ? ((fill>>1)&16'h7bef) : fill;

    // Text rows use 16 px character cells and a 5x7 font scaled by two.
    reg [79:0] label_text;
    reg [15:0] tint;
    reg [7:0] ch;
    reg [3:0] slot;
    wire [5:0] tx=x[9:4], ty=y[9:4];
    always @* begin
        label_text="          "; tint=MUTED; slot=0; ch=" ";
        if(ty==2 && tx>=8 && tx<18) begin
            slot=tx[3:0]-4'd8; label_text="HNU BLOCKS"; tint=TEXT;
        end else if(tx>=22 && tx<32) begin
            slot=tx[3:0]-4'd6;
            case(ty)
                2: begin
                    label_text=over ? "GAME OVER " : paused ? "PAUSED    " : "PLAY      ";
                    tint=over ? 16'hfaee : paused ? 16'hfeca : MINT;
                end
                5: label_text="SCORE     ";
                7: begin
                    ch=8'h30+score[(9-slot)*4+:4]; tint=TEXT;
                end
                10: label_text="NEXT      ";
                18: label_text="LINES  LVL";
                20: begin
                    if(slot<5) ch=8'h30+lines[(4-slot)*4+:4];
                    else if(slot>=7) ch=8'h30+level[(9-slot)*4+:4];
                    tint=TEXT;
                end
                24: begin label_text="SW2 PAUSE "; tint=MUTED; end
                26: begin label_text="SW3 REPLAY"; tint=MUTED; end
                default: ;
            endcase
        end else if(ty==26 && tx>=8 && tx<18) begin
            slot=tx[3:0]-4'd8; label_text="KEY3 TURN ";
        end
        if(ch==" ") ch=label_text[79-slot*8-:8];
    end
    wire ink;
    font_rom font(ch,y[3:1],x[3:1],ink);
    always @* begin
        rgb=BG;
        if(bars) begin
            if(x<80) rgb=16'hffff;
            else if(x<160) rgb=16'hffe0;
            else if(x<240) rgb=16'h07ff;
            else if(x<320) rgb=16'h07e0;
            else if(x<400) rgb=16'hf81f;
            else if(x<480) rgb=16'hf800;
            else if(x<560) rgb=16'h001f;
            else rgb=0;
        end else if(board) begin
            if(id!=0) rgb=tile;
            else rgb=(u==0 || v==0) ? GRID : PANEL;
        end else if(x>=126 && x<290 && y>=78 && y<402) rgb=EDGE;
        else if(ink) rgb=tint;
        else if(icon) rgb=tile;
        else if(x>=128 && x<512 && y>=60 && y<62) rgb=x<208 ? MINT : EDGE;
        else if(x>=336 && x<528 && ((y>=144 && y<264) || (y>=276 && y<350))) rgb=PANEL;
    end
endmodule

