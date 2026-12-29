`timescale 1ns/1ps
module tb_tetris_clear;
    reg clk=0, rst=1, lock_start=0, read_en=0, clear_start=0;
    reg signed [5:0] lock_x,lock_y;
    reg [15:0] lock_mask;
    reg [2:0] lock_type;
    reg [4:0] read_row;
    wire [39:0] read_data;
    wire busy,lock_done,clear_done;
    wire [4:0] cleared_count;
    wire [31:0] score;
    wire [15:0] total_lines;
    wire [7:0] level;
    reg [39:0] expected [0:19];
    integer n, row, c, kept, score_model=0, lines_model=0;
    tetris_board board (.*);
    tetris_score tally (.clk(clk),.rst(rst),.commit_lines(clear_done),.cleared_count(cleared_count),
                        .score(score),.total_lines(total_lines),.level(level));
    always #5 clk=~clk;
    always @(posedge clk) if (!rst && (board.zero_row || board.copy_row ||
                                      board.state == board.COMPACT_READ))
        if ((board.row_address < 20) !== 1'b1) $fatal(1,"illegal compaction address");

    task seed(input integer x,y,id, input [15:0] mask);
        integer bit_id;
        begin
            lock_x=x[5:0]; lock_y=y[5:0]; lock_type=id[2:0]; lock_mask=mask;
            lock_start=1;
            @(negedge clk);
            lock_start=0;
            do @(negedge clk); while (!lock_done);
            for (bit_id=0;bit_id<16;bit_id=bit_id+1)
                if (mask[bit_id]) expected[y+bit_id/4][4*(x+bit_id%4)+:4]=id[3:0];
        end
    endtask

    task compact(input integer count);
        begin
            clear_start=1;
            @(negedge clk);
            clear_start=0;
            if (!busy) $fatal(1,"clear did not start");
            do @(negedge clk); while (!clear_done);
            if (cleared_count !== count[4:0] || busy)
                $fatal(1,"clear count/ready mismatch");
            @(negedge clk);
            case (count)
                1: score_model=score_model+100*(1+lines_model/10);
                2: score_model=score_model+300*(1+lines_model/10);
                3: score_model=score_model+500*(1+lines_model/10);
                4: score_model=score_model+800*(1+lines_model/10);
                default: ;
            endcase
            lines_model=lines_model+count;
            if (clear_done || score !== score_model || total_lines != lines_model
                || level != 1+lines_model/10)
                $fatal(1,"score/lines/level mismatch: %0d/%0d/%0d",score,total_lines,level);
        end
    endtask

    task check_board;
        begin
            for (row=0;row<20;row=row+1) begin
                read_en=1;
                read_row=row[4:0];
                @(negedge clk);
                if (read_data !== expected[row])
                    $fatal(1,"compaction row %0d expected %h got %h",row,expected[row],read_data);
            end
            read_en=0;
        end
    endtask

    initial begin
        for (row=0;row<20;row=row+1) expected[row]=0;
        @(negedge clk);
        rst=0;
        do @(negedge clk); while (busy);
        seed(0,0,2,16'h0033);
        compact(0);
        check_board();
        for (n=1;n<=5;n=n+1) begin
            // Build nonconsecutive full rows with fixture fragments.
            for (c=0;c<(n==5 ? 1 : n);c=c+1) begin
                seed(0,19-2*c,1,16'h000f);
                seed(4,19-2*c,3,16'h000f);
                seed(8,19-2*c,7,16'h0003);
            end
            seed(6,18,6,16'h0001);
            // Reference compaction keeps all rows except the known fixture rows.
            kept=19;
            for (row=19;row>=0;row=row-1)
                if (!(row >= 19-2*((n==5 ? 1 : n)-1) && row%2==1)) begin
                    expected[kept]=expected[row];
                    kept=kept-1;
                end
            for (row=kept;row>=0;row=row-1) expected[row]=0;
            compact(n==5 ? 1 : n);
            check_board();
        end
        if (score != 1900 || total_lines != 11 || level != 2) $fatal(1,"final tally");
        rst=1;
        @(negedge clk);
        if (score != 0 || total_lines != 0 || level != 1) $fatal(1,"tally reset");
        $display("PASS A5 clear: 0/1/2/3/4 rows, ordered compaction, zero fill, score and level");
        $finish;
    end
    initial begin #500000; $fatal(1,"clear timeout"); end
endmodule
