`timescale 1ns/1ps
module tb_audio_video;
    reg clk=0,rst=1,en=0;
    always #20 clk=~clk;
    wire valid,pwm,acr;
    wire [23:0] pcm;
    m0_audio audio(clk,rst,en,valid,pcm,pwm,acr);
    reg de=0,vs=1;reg [23:0] rgb=0;
    wire user,vvalid,last;wire [23:0] data;
    video_rgb_to_axis_640x480 axis(clk,rst,vs,de,rgb,user,vvalid,last,data);
    integer samples=0,acrs=0,cycles=0,gap=0,lasts=0,sofs=0,pixels=0;
    reg count_audio=0,count_video=0;
    always @(negedge clk)begin
        if(count_audio)begin
            cycles=cycles+1;gap=gap+1;
            if(valid)begin
                samples=samples+1;
                if(samples>1 && gap!=520 && gap!=521)$fatal(1,"bad sample spacing %0d",gap);
                gap=0;
            end
            if(acr)acrs=acrs+1;
        end
        if(count_video && vvalid)begin
            pixels=pixels+1;
            if(last)begin lasts=lasts+1;if(pixels%640!=0)$fatal(1,"TLAST position");end
            if(user)sofs=sofs+1;
        end
    end
    initial begin
        repeat(5)@(negedge clk);rst=0;en=1;count_audio=1;
        repeat(250000)@(posedge clk);
        @(negedge clk);count_audio=0;
        if(samples!=480 || acrs!=10)$fatal(1,"sample rate %0d acr %0d",samples,acrs);
        rst=1;repeat(3)@(negedge clk);rst=0;count_video=1;vs=0;
        repeat(5)@(negedge clk);
        repeat(3)begin
            de=1;repeat(640)begin @(negedge clk);rgb=rgb+1;end
            de=0;repeat(160)@(negedge clk);
        end
        if(pixels!=1920 || lasts!=3 || sofs!=1)$fatal(1,"video pixel=%0d last=%0d sof=%0d",pixels,lasts,sofs);
        $display("PASS audio: 48000 samples/s, 520/521 cycles; video: exact 640-pixel TLAST/SOF");$finish;
    end
    initial begin #20000000;$fatal(1,"timeout");end
endmodule
