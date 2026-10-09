`timescale 1ns/1ps
module tb_spi;
    reg clk=0,rst=1,request=0,miso=1;always #20 clk=~clk;
    wire cs,sck,mosi,ack;wire [7:0] rx;
    reg [7:0] response=8'ha6,tx_seen=0;
    integer sent=0,received=0;time previous=0;
    spi_master dut(clk,rst,cs,sck,mosi,miso,1'b1,1'b1,1'b0,16'd0,request,ack,8'h53,rx);
    always @(negedge sck)if(!rst)begin
        if(previous!=0 && $time-previous!=160)$fatal(1,"SPI period %0t",$time-previous);
        previous=$time;
        miso<=#60 response[7-sent];sent=sent+1;
    end
    always @(posedge sck)if(!rst && request)begin
        tx_seen={tx_seen[6:0],mosi};received=received+1;
    end
    initial begin
        repeat(4)@(negedge clk);rst=0;repeat(3)@(negedge clk);request=1;
        wait(ack);@(negedge clk);
        if(rx!==8'ha6 || tx_seen!==8'h53 || sent!=8 || received!=8)
            $fatal(1,"SPI exchange rx=%h tx=%h sent=%d received=%d",rx,tx_seen,sent,received);
        request=0;
        $display("PASS SPI mode3, 6.25MHz at 25MHz control, MOSI/MISO, 60ns card response delay");$finish;
    end
    initial begin #100000;$fatal(1,"SPI timeout");end
endmodule
