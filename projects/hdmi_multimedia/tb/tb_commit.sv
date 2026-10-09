`timescale 1ns/1ps
module tb_commit;
    reg clk=0,rst=1,vs=1,request=0,buf_req=0;
    always #7 clk=~clk;
    wire ack,buf_out,valid;
    m0_frame_commit dut(clk,rst,vs,request,buf_req,ack,buf_out,valid);
    initial begin
        repeat(4)@(negedge clk);rst=0;
        buf_req=1;request=1;repeat(10)@(negedge clk);
        if(ack||valid)$fatal(1,"committed before frame edge");
        vs=0;repeat(3)@(negedge clk);
        if(!ack||!valid||!buf_out)$fatal(1,"commit failed");
        buf_req=0;request=0;repeat(8)@(negedge clk);
        if(!buf_out)$fatal(1,"changed within frame");
        vs=1;repeat(5)@(negedge clk);vs=0;repeat(3)@(negedge clk);
        if(ack||buf_out)$fatal(1,"second commit failed");
        $display("PASS bundled buffer handoff only at frame boundary");$finish;
    end
endmodule
