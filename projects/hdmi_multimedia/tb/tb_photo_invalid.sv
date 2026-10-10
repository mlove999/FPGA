`timescale 1ns/1ps
module tb_photo_invalid;
    reg clk=0,rst=1,de=0,vs=1;
    wire re,hs1,vs1,de1;wire [23:0] rgb;
    reg [23:0] data=24'hdeadde;reg valid=1;
    m0_photo_output dut(clk,rst,re,data,valid,1'b0,vs,de,hs1,vs1,de1,rgb);
    always #20 clk=~clk;
    task ticks(input integer n);repeat(n)@(negedge clk);endtask
    initial begin
        ticks(4);rst=0;de=1;ticks(50);
        if(!de1 || rgb!=24'hdeadde)$fatal(1,"normal output failed");
        // FIFO holds its old value while empty: invalid data must never leak.
        valid=0;ticks(2);
        if(rgb!=0)$fatal(1,"stale FIFO RGB leaked");
        valid=1;data=24'h123456;ticks(10);
        if(rgb!=0)$fatal(1,"misaligned remainder of damaged frame leaked");
        de=0;ticks(30);vs=0;ticks(4);vs=1;ticks(30);de=1;ticks(50);
        if(!de1 || rgb!=24'h123456)$fatal(1,"next frame failed to recover");
        $display("PASS photo invalid: stale B pixels suppressed, poisoned remainder hidden, next VS recovers full aligned frame");$finish;
    end
endmodule
