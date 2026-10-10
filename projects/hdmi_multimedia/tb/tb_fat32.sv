`timescale 1ns/1ps
module tb_fat32 #(parameter TEST_CASE=0);
    reg clk=0,rst=1,scan=0,load=0;always #5 clk=~clk;
    wire done,ready,source_done,wreq,pvalid,req;wire [2:0] count;
    wire [3:0] error;wire [23:0] pixel;wire [31:0] address;
    reg ack=0,valid=0,ending=0,space=1;reg [7:0] data=0;
    reg [7:0] block[0:511];integer pos=-1,k,logical_sector,seen=0,ticks=0,ack_tail=0;
    m0_fat32_bmp #(.TIMEOUT_CYCLES(100000)) dut(clk,rst,1'b1,scan,done,count,load,2'd0,
        ready,source_done,error,wreq,ack,pvalid,pixel,space,req,address,data,valid,ending);
    task put16(input integer o,input integer v);begin block[o]=v;block[o+1]=v>>8;end endtask
    task put32(input integer o,input integer v);begin put16(o,v);put16(o+2,v>>16);end endtask
    task make_block(input integer lba);
        integer i,off,component,sector,pidx;
        begin
            sector=lba;
            if(TEST_CASE==1 && lba!=0)sector=lba-2048;
            for(i=0;i<512;i=i+1)block[i]=0;
            if(TEST_CASE==1 && lba==0)begin
                block[450]=8'h0c;put32(454,2048);put32(458,71000);put16(510,16'haa55);
            end else if(sector==0)begin block[0]=8'heb;put16(11,512);block[13]=(TEST_CASE==2)?3:1;put16(14,1);block[16]=1;
                put32(32,71000);put32(36,600);put32(44,2);put16(510,16'haa55);end
            else if(sector==601)begin
                if(TEST_CASE>=7)begin
                    // Ignore root BMPs once PHOTO is discovered, even after 4 entries.
                    for(i=0;i<4;i=i+1)begin
                        block[i*32]="R";block[i*32+8]="B";block[i*32+9]="M";block[i*32+10]="P";
                        block[i*32+11]=8'h20;put16(i*32+26,3);put32(i*32+28,921654);
                    end
                    block[128]="P";block[129]="H";block[130]="O";block[131]="T";block[132]="O";
                    for(i=133;i<139;i=i+1)block[i]=" ";block[139]=8'h10;put16(154,4);
                end else begin
                block[0]="T";block[1]="E";block[2]="S";block[3]="T";
                for(i=4;i<8;i=i+1)block[i]=" ";block[8]="B";block[9]="M";block[10]="P";
                block[11]=8'h20;put16(26,3);put32(28,921654);
                end
            end else if(sector==603 && TEST_CASE>=7)begin
                // A full directory cluster with no BMP; follow fragmented chain 4->6.
                for(i=0;i<16;i=i+1)begin block[i*32]=8'he5;block[i*32+11]=8'h20;end
            end else if(sector==605 && TEST_CASE>=7)begin
                if(TEST_CASE!=8)begin
                    block[0]="P";block[1]="I";block[2]="C";
                    for(i=3;i<8;i=i+1)block[i]=" ";block[8]="B";block[9]="M";block[10]="P";
                    block[11]=8'h20;put16(26,3);put32(28,921654);
                end
            end else if(sector>=1 && sector<=600)begin
                // File uses odd clusters 3,5,7,... rather than consecutive LBAs.
                for(i=0;i<128;i=i+1)begin
                    k=(sector-1)*128+i;
                    if(k==2)put32(i*4,32'h0fffffff);
                    else if(TEST_CASE>=7 && k==4)put32(i*4,6);
                    else if(TEST_CASE>=7 && k==6)put32(i*4,32'h0fffffff);
                    else if(k>=3 && k%2==1)put32(i*4,(TEST_CASE==6)?32'h0fffffff:k+2);
                end
            end else if(sector>=602 && (sector-602)%2==0)begin
                logical_sector=(sector-602)/2;
                for(i=0;i<512;i=i+1)begin
                    off=logical_sector*512+i;
                    if(off>=54 && off<921654)begin
                        component=(off-54)%3;
                        pidx=(off-54)/3;
                        if(TEST_CASE==7)case(component)
                            0:block[i]=(pidx>>16)^8'h55;
                            1:block[i]=pidx>>8;
                            2:block[i]=pidx;
                        endcase
                        else case(component)0:block[i]=8'h12;1:block[i]=8'h34;2:block[i]=8'h56;endcase
                    end
                end
                if(logical_sector==0)begin block[0]="B";block[1]="M";put32(2,921654);put32(10,54);
                    put32(14,40);put32(18,(TEST_CASE==3)?320:640);put32(22,480);put16(26,1);put16(28,24);end
            end
        end
    endtask
    always @(negedge clk)begin
        valid=0;ending=0;ticks=ticks+1;space=(ticks%13<9);
        if(wreq)begin ack=1;ack_tail=5;end
        else if(ack_tail>0)begin ack=1;ack_tail=ack_tail-1;end
        else ack=0;
        if(pos>=0)begin
            if(TEST_CASE==4 && pos==511)begin ending=1;pos=513;end
            else if(pos<512)begin data=block[pos];valid=1;pos=pos+1;end
            else if(pos==512)begin ending=1;pos=513;end
            else if(!req)pos=-1;
        end else if(req && TEST_CASE!=5)begin make_block(address);pos=0;end
        if(pvalid)begin
            if(ack)$fatal(1,"pixel sent during FIFO reset ACK");
            if(TEST_CASE==7)begin
                if(pixel!=={8'(seen),8'(seen>>8),8'((seen>>16)^8'h55)})
                    $fatal(1,"PHOTO pixel position %0d mismatch %h",seen,pixel);
            end else if(pixel!==24'h563412)$fatal(1,"RGB mismatch %h",pixel);
            seen=seen+1;
        end
    end
    initial begin
        repeat(5)@(negedge clk);rst=0;scan=1;@(negedge clk);scan=0;
        wait(done);@(negedge clk);
        if(TEST_CASE==2 || TEST_CASE==4 || TEST_CASE==5)begin
            if(error!=((TEST_CASE==2)?4:((TEST_CASE==4)?2:1)))$fatal(1,"unexpected mount error %0d",error);
            $display("PASS FAT32 mount rejection case %0d error %0d",TEST_CASE,error);$finish;
        end
        if(TEST_CASE==8)begin
            if(error!=0||count!=0)$fatal(1,"empty PHOTO must not fall back to root photos");
            $display("PASS empty PHOTO: root entries discarded, fragmented directory scanned");$finish;
        end
        if(error!=0||count!=1)$fatal(1,"mount scan error %0d count %0d",error,count);
        if(TEST_CASE==1)begin $display("PASS MBR FAT32 partition scan");$finish;end
        load=1;@(negedge clk);load=0;
        wait(source_done||error!=0);repeat(3)@(negedge clk);
        if(TEST_CASE==3 || TEST_CASE==6)begin
            if(error!=((TEST_CASE==3)?7:6))$fatal(1,"unexpected file error %0d",error);
            if(source_done)$fatal(1,"partial frame published");
            $display("PASS BMP rejection case %0d error %0d",TEST_CASE,error);$finish;
        end
        if(error!=0||seen!=307200)$fatal(1,"load error %0d pixels %0d",error,seen);
        $display("PASS FAT32 fragmented file, RGB ordering, all 307200 pixels and FIFO backpressure");$finish;
    end
    initial begin #100000000;$fatal(1,"timeout state=%0d err=%0d seen=%0d",dut.state,error,seen);end
endmodule
module tb_fat32_mbr;tb_fat32 #(.TEST_CASE(1)) test();endmodule
module tb_fat32_bad_bpb;tb_fat32 #(.TEST_CASE(2)) test();endmodule
module tb_fat32_bad_bmp;tb_fat32 #(.TEST_CASE(3)) test();endmodule
module tb_fat32_short_sector;tb_fat32 #(.TEST_CASE(4)) test();endmodule
module tb_fat32_timeout;tb_fat32 #(.TEST_CASE(5)) test();endmodule
module tb_fat32_short_chain;tb_fat32 #(.TEST_CASE(6)) test();endmodule
module tb_fat32_photo;tb_fat32 #(.TEST_CASE(7)) test();endmodule
module tb_fat32_empty_photo;tb_fat32 #(.TEST_CASE(8)) test();endmodule
