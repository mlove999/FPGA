`timescale 1ns/1ps
module tb_control_busy;
    reg clk=0,rst=1,kn=1,source=0,finished=0,ack=0,scan_done=0;
    reg [2:0] count=2;always #5 clk=~clk;
    wire scan,load,req,bufsel,auto_on;wire [1:0] image,writebuf;wire [3:0] status;
    integer loads=0;
    m0_player_control #(.CLOCK_HZ(1000)) dut(clk,rst,kn,1'b1,1'b1,1'b1,
        scan_done,count,source,4'd0,finished,ack,scan,load,image,writebuf,req,bufsel,auto_on,status);
    task ticks(input integer n);repeat(n)@(negedge clk);endtask
    task press;begin kn=0;ticks(25);kn=1;ticks(25);end endtask
    always @(negedge clk)if(load)loads=loads+1;
    initial begin
        ticks(4);rst=0;wait(scan);ticks(2);scan_done=1;wait(load);ticks(2);
        press();if(dut.pending)$fatal(1,"queued during loading");
        source=1;ticks(1);source=0;finished=~finished;wait(req);ticks(4);
        press();if(dut.pending||loads!=1)$fatal(1,"queued while transition ACK pending");
        ack=req;wait(status==4);ticks(60);
        if(loads!=1)$fatal(1,"busy key replayed");
        count=1;press();ticks(40);if(loads!=1)$fatal(1,"single image reloaded");
        count=2;press();ticks(4);if(loads!=2)$fatal(1,"idle key ignored");
        $display("PASS busy requests ignored during load/transition, no replay, single-photo stable, idle next accepted");$finish;
    end
    initial begin #100000;$fatal(1,"busy control timeout");end
endmodule
