`timescale 1ns/1ps
// Read-only FAT32 PHOTO directory BMP loader, root BMP fallback for old cards.
// Up to four short-name .BMP entries; directory and file FAT chains may fragment.
// Only positive-height 640x480 RGB24 BI_RGB is accepted (write-side Y flip).
module m0_fat32_bmp #(
    parameter TIMEOUT_CYCLES=200000000,
    parameter MAX_DIRECTORY_SECTORS=4096
)(
    input clk,input rst,input sd_init_done,
    input scan_start,output reg scan_done,output reg [2:0] image_count,
    input load_start,input [1:0] load_index,output ready,
    output reg source_done,output reg [3:0] error_code,
    output reg write_req,input write_req_ack,
    output reg pixel_valid,output reg [23:0] pixel,input pixel_ready,
    output reg sec_req,output reg [31:0] sec_addr,
    input [7:0] sec_data,input sec_valid,input sec_end
);
    localparam IDLE=0,WAIT_SD=1,READ_WAIT=2,BOOT=3,BPB=4,DIR=5,
        DIR_NEXT=6,FAT=7,FILE_HEADER=8,WRITE_ACK=9,FILE_DATA=10,
        FILE_NEXT=11,FAILED=12,WRITE_RELEASE=13,DIR_FETCH=14,DIR_LATCH=15;
    reg [3:0] state,return_state,fat_return;
    // One synchronous read port permits an actual 512x8 block RAM.
    reg [7:0] bytes[0:511];
    reg [7:0] header[0:63],dir_entry[0:31];
    reg [4:0] entry_pos;
    reg [7:0] sector_byte,mbr_type;
    reg [31:0] mbr_lba,fat_word;
    reg [15:0] signature;
    reg byte_loaded;
    reg [9:0] received;
    reg [31:0] watchdog;
    reg [31:0] partition,fat_base,data_base,total_sectors,fat_sectors;
    reg [31:0] cluster_count,root_cluster,current_cluster,file_cluster;
    reg [7:0] sectors_per_cluster,cluster_sector;
    reg [8:0] directory_offset,fat_offset;
    reg [31:0] directory_sectors,chain_steps;
    reg [31:0] image_cluster[0:3],image_size[0:3];
    reg [31:0] file_size,file_pos,pixel_offset,pixels_sent;
    reg [9:0] byte_pos;
    reg [1:0] component;
    reg [7:0] blue,green;
    wire [8:0] sector_read_addr=(state==DIR_FETCH || state==DIR_LATCH)?
        directory_offset+{4'd0,entry_pos}:byte_pos[8:0];
    always @(posedge clk)begin
        if(state==READ_WAIT && sec_valid && received<512)bytes[received[8:0]]<=sec_data;
        sector_byte<=bytes[sector_read_addr];
    end
    reg mounted,photo_directory;
    wire is_photo=dir_entry[0]=="P" && dir_entry[1]=="H" &&
        dir_entry[2]=="O" && dir_entry[3]=="T" &&
        dir_entry[4]=="O" && dir_entry[5]==" " &&
        dir_entry[6]==" " && dir_entry[7]==" " &&
        dir_entry[8]==" " && dir_entry[9]==" " &&
        dir_entry[10]==" " && (dir_entry[11]&8'h18)==8'h10;
    integer i;
    function [15:0] le16;
        input [8:0] o;
        begin le16=(o==510)?signature:{header[o+9'd1],header[o]};end
    endfunction
    function [31:0] le32;
        input [8:0] o;
        begin le32=(o==454)?mbr_lba:{header[o+9'd3],header[o+9'd2],header[o+9'd1],header[o]};end
    endfunction
    function [31:0] cluster_lba;
        input [31:0] c;
        begin cluster_lba=data_base+((c-2)<<log2_spc(sectors_per_cluster));end
    endfunction
    // Explicit array references keep event-driven simulation sensitive to RAM
    // updates; constant-argument functions hide dependencies in Verilog tools.
    wire [31:0] fat_next={4'd0,fat_word[27:0]};
    wire [31:0] dir_cluster={dir_entry[21],dir_entry[20],dir_entry[27],dir_entry[26]};
    wire [31:0] dir_size={dir_entry[31],dir_entry[30],dir_entry[29],dir_entry[28]};
    wire [31:0] bpb_total=({header[20],header[19]}!=0)?{16'd0,header[20],header[19]}:{header[35],header[34],header[33],header[32]};
    wire [31:0] bpb_fat_size={header[39],header[38],header[37],header[36]};
    wire [31:0] bpb_overhead={16'd0,header[15],header[14]}+
        ((header[16]==2)?(bpb_fat_size<<1):bpb_fat_size);
    function [3:0] log2_spc;
        input [7:0] spc;
        begin
            case(spc)
                1:log2_spc=0;2:log2_spc=1;4:log2_spc=2;8:log2_spc=3;
                16:log2_spc=4;32:log2_spc=5;64:log2_spc=6;default:log2_spc=7;
            endcase
        end
    endfunction
    // FAT32 sectors/cluster is a power of two, never synthesize a divider.
    wire [31:0] bpb_clusters=(bpb_total-bpb_overhead)>>log2_spc(header[13]);
    assign ready=(state==IDLE);
    task read_sector;
        input [31:0] address;
        input [3:0] next_state;
        begin sec_addr<=address;sec_req<=1;received<=0;watchdog<=0;
            return_state<=(next_state==DIR)?DIR_FETCH:next_state;entry_pos<=0;byte_loaded<=0;state<=READ_WAIT;end
    endtask
    task fail;
        input [3:0] code;
        begin error_code<=code;state<=FAILED;sec_req<=0;write_req<=0;end
    endtask
    always @(posedge clk or posedge rst) begin
        if(rst) begin
            entry_pos<=0;byte_loaded<=0;mbr_type<=0;mbr_lba<=0;fat_word<=0;signature<=0;
            state<=IDLE;return_state<=IDLE;fat_return<=IDLE;received<=0;watchdog<=0;
            scan_done<=0;image_count<=0;source_done<=0;error_code<=0;
            sec_req<=0;sec_addr<=0;write_req<=0;pixel_valid<=0;pixel<=0;
            partition<=0;fat_base<=0;data_base<=0;total_sectors<=0;fat_sectors<=0;
            cluster_count<=0;root_cluster<=0;current_cluster<=0;file_cluster<=0;
            sectors_per_cluster<=0;cluster_sector<=0;directory_offset<=0;fat_offset<=0;
            directory_sectors<=0;chain_steps<=0;file_size<=0;file_pos<=0;
            pixel_offset<=0;pixels_sent<=0;byte_pos<=0;component<=0;blue<=0;green<=0;mounted<=0;photo_directory<=0;
            for(i=0;i<4;i=i+1)begin image_cluster[i]<=0;image_size[i]<=0;end
        end else begin
            pixel_valid<=0;source_done<=0;
            case(state)
                IDLE: begin
                    if(scan_start) begin scan_done<=0;image_count<=0;error_code<=0;mounted<=0;photo_directory<=0;state<=WAIT_SD;end
                    else if(load_start && mounted && load_index<image_count) begin
                        error_code<=0;current_cluster<=image_cluster[load_index];
                        file_cluster<=image_cluster[load_index];file_size<=image_size[load_index];
                        cluster_sector<=0;chain_steps<=0;file_pos<=0;component<=0;pixels_sent<=0;
                        read_sector(cluster_lba(image_cluster[load_index]),FILE_HEADER);
                    end
                end
                WAIT_SD: if(sd_init_done) begin partition<=0;read_sector(0,BOOT);end
                READ_WAIT: begin
                    if(watchdog>=TIMEOUT_CYCLES-1) fail(4'd1);
                    else watchdog<=watchdog+1'b1;
                    if(sec_valid)begin
                        if(received<64)header[received[5:0]]<=sec_data;
                        if(received==450)mbr_type<=sec_data;
                        if(received>=454 && received<=457)mbr_lba[(received-454)*8 +: 8]<=sec_data;
                        if(received==510)signature[7:0]<=sec_data;
                        if(received==511)signature[15:8]<=sec_data;
                        if(return_state==FAT && received[8:2]==fat_offset[8:2])
                            fat_word[received[1:0]*8 +: 8]<=sec_data;
                        received<=received+1'b1;
                    end
                    if(sec_end)begin
                        sec_req<=0;
                        if(received==512)state<=return_state;
                        else fail(4'd2);
                    end
                end
                BOOT: begin
                    if(le16(510)!=16'haa55)fail(4'd3);
                    else if(le16(11)==512 && header[13]!=0 && le16(17)==0 && le32(36)!=0)state<=BPB;
                    else if(mbr_type==8'h0b || mbr_type==8'h0c)begin
                        partition<=le32(454);read_sector(le32(454),BPB);
                    end else fail(4'd3);
                end
                BPB: begin
                    if(le16(510)!=16'haa55 || le16(11)!=512 || header[13]==0 ||
                       (header[13]&(header[13]-1))!=0 || header[13]>128 ||
                       le16(17)!=0 || le16(22)!=0 || le16(42)!=0 ||
                       le16(14)==0 || header[16]==0 || header[16]>2 ||
                       le32(36)==0 || bpb_total<=bpb_overhead || bpb_clusters<65525 ||
                       bpb_clusters>32'h0ffffff5 || le32(44)<2 || le32(44)>=bpb_clusters+2 ||
                       ((le16(40)&16'h0080)!=0 && (le16(40)&16'h000f)>=header[16]))fail(4'd4);
                    else begin
                        // Respect BPB active-FAT selection when mirroring is disabled.
                        fat_base<=partition+le16(14)+((header[40][7] && header[40][0])?bpb_fat_size:0);
                        data_base<=partition+bpb_overhead;total_sectors<=bpb_total;fat_sectors<=le32(36);
                        sectors_per_cluster<=header[13];cluster_count<=bpb_clusters;
                        root_cluster<=le32(44);current_cluster<=le32(44);cluster_sector<=0;
                        directory_offset<=0;directory_sectors<=0;chain_steps<=0;mounted<=1;
                        read_sector(partition+bpb_overhead+((le32(44)-2)<<log2_spc(header[13])),DIR);
                    end
                end
                DIR_FETCH:state<=DIR_LATCH;
                DIR_LATCH:begin
                    dir_entry[entry_pos]<=sector_byte;
                    if(entry_pos==31)state<=DIR;
                    else begin entry_pos<=entry_pos+1'b1;state<=DIR_FETCH;end
                end
                DIR: begin
                    if(!photo_directory && is_photo)begin
                        if(dir_cluster<2 || dir_cluster>=cluster_count+2)fail(4'd5);
                        else begin
                            photo_directory<=1;image_count<=0;current_cluster<=dir_cluster;
                            cluster_sector<=0;directory_offset<=0;directory_sectors<=0;chain_steps<=0;
                            read_sector(cluster_lba(dir_cluster),DIR);
                        end
                    end else if(dir_entry[0]==0 || (photo_directory && image_count==4))begin scan_done<=1;state<=IDLE;end
                    else begin
                        if(dir_entry[0]!=8'he5 && (dir_entry[11]&8'h18)==0 &&
                           dir_entry[11]!=8'h0f &&
                           (dir_entry[8]=="B" || dir_entry[8]=="b") &&
                           (dir_entry[9]=="M" || dir_entry[9]=="m") &&
                           (dir_entry[10]=="P" || dir_entry[10]=="p") &&
                           image_count<4 && dir_cluster>=2 && dir_cluster<cluster_count+2 && dir_size>=921654)begin
                            image_cluster[image_count[1:0]]<=dir_cluster;
                            image_size[image_count[1:0]]<=dir_size;image_count<=image_count+1'b1;
                        end
                        if(directory_offset==480)state<=DIR_NEXT;
                        else begin directory_offset<=directory_offset+32;entry_pos<=0;state<=DIR_FETCH;end
                    end
                end
                DIR_NEXT: begin
                    directory_offset<=0;directory_sectors<=directory_sectors+1'b1;
                    if(directory_sectors>=MAX_DIRECTORY_SECTORS-1)fail(4'd5);
                    else if(cluster_sector+1<sectors_per_cluster)begin
                        cluster_sector<=cluster_sector+1'b1;
                        read_sector(cluster_lba(current_cluster)+cluster_sector+1,DIR);
                    end else begin
                        fat_offset<={current_cluster[6:0],2'b00};fat_return<=DIR;
                        read_sector(fat_base+(current_cluster>>7),FAT);
                    end
                end
                FAT: begin
                    chain_steps<=chain_steps+1'b1;
                    if(fat_next>=32'h0ffffff8 && fat_return==DIR)begin scan_done<=1;state<=IDLE;end
                    else if(fat_next<2 || fat_next>=cluster_count+2 || chain_steps>=cluster_count ||
                        (current_cluster>>7)>=fat_sectors)fail(4'd6);
                    else begin
                        current_cluster<=fat_next;cluster_sector<=0;
                        if(fat_return==DIR)read_sector(cluster_lba(fat_next),DIR);
                        else begin byte_pos<=0;read_sector(cluster_lba(fat_next),FILE_DATA);end
                    end
                end
                FILE_HEADER: begin
                    if(header[0]!="B" || header[1]!="M" || le32(14)<40 || le32(18)!=640 ||
                       le32(22)!=480 || le16(26)!=1 || le16(28)!=24 || le32(30)!=0 ||
                       le32(10)<54 || le32(10)>file_size ||
                       file_size-le32(10)<921600 || le32(2)>file_size || le32(2)<le32(10)+921600)fail(4'd7);
                    else begin pixel_offset<=le32(10);write_req<=1;watchdog<=0;state<=WRITE_ACK;end
                end
                WRITE_ACK: begin
                    if(write_req_ack)begin write_req<=0;byte_pos<=0;state<=WRITE_RELEASE;end
                    else if(watchdog>=TIMEOUT_CYCLES-1)fail(4'd8);
                    else watchdog<=watchdog+1'b1;
                end
                WRITE_RELEASE: begin
                    // The ACK remains high while the memory-side FIFO is cleared.
                    // Do not stream the first pixel until its reset is released.
                    if(!write_req_ack)state<=FILE_DATA;
                    else if(watchdog>=TIMEOUT_CYCLES-1)fail(4'd8);
                    else watchdog<=watchdog+1'b1;
                end
                FILE_DATA: begin
                    // Honor FIFO backpressure before consuming the third component.
                    if(!byte_loaded)byte_loaded<=1;
                    else if(file_pos<pixel_offset || component!=2 || pixel_ready)begin
                        byte_loaded<=0;
                        file_pos<=file_pos+1'b1;
                        if(file_pos>=pixel_offset)begin
                            case(component)
                                0:begin blue<=sector_byte;component<=1;end
                                1:begin green<=sector_byte;component<=2;end
                                2:begin
                                    pixel<={sector_byte,green,blue};pixel_valid<=1;component<=0;
                                    pixels_sent<=pixels_sent+1'b1;
                                end
                            endcase
                        end
                        if(file_pos>=pixel_offset && component==2 && pixels_sent==307199)begin
                            source_done<=1;state<=IDLE;
                        end else if(byte_pos==511)state<=FILE_NEXT;
                        else byte_pos<=byte_pos+1'b1;
                    end
                end
                FILE_NEXT: begin
                    byte_pos<=0;
                    if(file_pos>=file_size)fail(4'd9);
                    else if(cluster_sector+1<sectors_per_cluster)begin
                        cluster_sector<=cluster_sector+1'b1;
                        read_sector(cluster_lba(current_cluster)+cluster_sector+1,FILE_DATA);
                    end else begin
                        fat_offset<={current_cluster[6:0],2'b00};fat_return<=FILE_DATA;
                        read_sector(fat_base+(current_cluster>>7),FAT);
                    end
                end
                FAILED: begin sec_req<=0;write_req<=0;scan_done<=1;state<=IDLE;end
                default:fail(4'd15);
            endcase
        end
    end
endmodule
