`timescale 1ns/1ps
module tb_cube_control;
    reg clk=0,rst=1,vs=1,request=0,buf_req=0,direct=0;
    reg [1:0] duration=1;wire ack,buffer,valid,target,active;wire [7:0] phase;
    m0_cube_transition dut(clk,rst,vs,request,buf_req,direct,duration,ack,buffer,valid,target,active,phase);
    always #7 clk=~clk;
    task ticks(input integer n);repeat(n)@(negedge clk);endtask
    task edge_frame;begin vs=1;ticks(6);vs=0;ticks(6);end endtask
    integer frames,step;
    initial begin
        ticks(4);rst=0;request=1;buf_req=1;ticks(10);
        if(valid||ack)$fatal(1,"early first frame");edge_frame();
        if(!valid||!buffer||active||!ack)$fatal(1,"first frame");
        for(integer mode=0;mode<3;mode=mode+1)begin
            duration=mode;request=~request;buf_req=~buffer;ticks(10);edge_frame();
            if(!active||phase!=0||ack==request)$fatal(1,"start");
            frames=(mode==0)?30:((mode==1)?60:120);step=120/frames;
            for(integer n=1;n<=frames;n=n+1)begin
                edge_frame();
                if(n<frames)begin if(!active||phase!=n*step||ack==request)$fatal(1,"phase/ownership");end
                else if(active||phase!=0||buffer!=buf_req||ack!=request)$fatal(1,"exact terminal frame");
            end
        end
        direct=1;request=~request;buf_req=~buffer;ticks(10);edge_frame();
        if(active||buffer!=buf_req||ack!=request)$fatal(1,"direct");
        $display("PASS cube control: 30/60/120 frames, common phase, boundary-only progression, delayed ACK and exact terminal/direct handoff");$finish;
    end
    initial begin #1000000;$fatal(1,"cube control timeout");end
endmodule
