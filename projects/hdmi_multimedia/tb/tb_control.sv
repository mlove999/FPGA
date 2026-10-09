`timescale 1ns/1ps
module tb_control;
    reg clk=0,rst=1;always #5 clk=~clk;
    reg kn=1,ka=1,sd=0,scan_done=0,source_done=0,finish=0,ack=0;
    reg [3:0] err=0;
    wire scan,load,req,bufsel,auto_on;wire [1:0] image,writebuf;wire [3:0] status;
    integer loads=0;
    m0_player_control #(.CLOCK_HZ(1000),.AUTO_SECONDS(1)) dut(
        clk,rst,kn,ka,sd,1'b1,scan_done,3'd2,source_done,err,finish,ack,
        scan,load,image,writebuf,req,bufsel,auto_on,status);
    task ticks(input integer n);repeat(n)@(negedge clk);endtask
    task press_next;begin kn=0;ticks(25);kn=1;ticks(25);end endtask
    always @(negedge clk)if(load)loads=loads+1;
    initial begin
        ticks(5);rst=0;sd=1;wait(scan);ticks(2);scan_done=1;
        wait(load);ticks(2);
        if(image!=0 || writebuf!=0)$fatal(1,"initial frame target");
        source_done=1;ticks(1);source_done=0;ticks(10);
        if(req!=0)$fatal(1,"commit before SDRAM write completion");
        finish=~finish;wait(req);ticks(8);
        kn=0;ticks(3);kn=1;ticks(25);
        if(loads!=1)$fatal(1,"debounce or pre-ACK ownership");
        ack=req;wait(status==4);ticks(3);
        press_next();wait(loads==2);ticks(2);
        if(image!=1 || writebuf!=1)$fatal(1,"next frame target");
        source_done=1;ticks(1);source_done=0;finish=~finish;
        wait(req==0);ticks(5);ack=req;wait(status==4);
        ka=0;ticks(25);ka=1;ticks(25);wait(auto_on);
        wait(loads==3);ticks(2);
        if(image!=0 || writebuf!=0)$fatal(1,"auto_on wrap target");
        err=7;ticks(10);
        if(status!=7 || auto_on || req!=0)$fatal(1,"partial/error frame committed");
        rst=1;ticks(4);rst=0;err=0;sd=0;ticks(4);
        if(status!=0 || req!=0)$fatal(1,"reset recovery");
        $display("PASS player ownership, completion handshake, debounce, next, autoplay and error/reset");$finish;
    end
    initial begin #1000000;$fatal(1,"control timeout state=%d loads=%d",dut.state,loads);end
endmodule

