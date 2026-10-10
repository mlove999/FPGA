`timescale 1ns/1ps
// Full-resolution trapezoid warp. Vendor SDRAM requires aligned four-word reads.
// Prefix/tail padding is tagged for discard; drain at source-row/face/page
// changes. Rendered-pixel FIFO capacity is reserved before each bounded batch.
module m0_cube_reader #(
    parameter MEM_DATA_BITS=32,ADDR_BITS=21,BURST_BITS=9,FIFO_DEPTH=4096,BURST_SIZE=128
)(
    input rst,input mem_clk,input Sdr_init_done,input Sdr_init_ref_vld,input Sdr_busy,
    input Sdr_rd_en,input [31:0] Sdr_rd_dout,input App_wr_busy,output O_rd_busy,
    output App_rd_en,output [ADDR_BITS-1:0] App_rd_addr,
    input read_req,output reg read_req_ack,output read_finish,
    input [ADDR_BITS-1:0] read_addr_0,read_addr_1,read_addr_2,read_addr_3,
    input [1:0] read_addr_index,input [ADDR_BITS-1:0] read_len,
    output reg fifo_aclr,input [7:0] phase,input target_buffer,input [12:0] wrusedw,
    output reg render_valid,output reg [31:0] render_data
);
    localparam IDLE=0,ACK=1,SET_FACE=2,PREP=3,CHECK=4,SEND=5,DRAIN=6,NEXT_FACE=7,END_FRAME=8;
    reg [3:0] state;
    reg [2:0] req_sync;reg [7:0] phase0,phase1,frame_phase;
    reg target0,target1;reg [1:0] index0,index1;
    reg [ADDR_BITS-1:0] base_a,base_b,address;
    reg [8:0] row,source_row;
    reg face;
    reg [9:0] source_x,pixels_left;
    reg [23:0] sample_position;
    reg [21:0] sample_step;
    reg signed [31:0] sample_y,y_step;
    reg [8:0] gain;
    reg [BURST_BITS-1:0] burst_count,outstanding;
    reg [3:0] guard;
    reg [127:0] keep_tags;
    reg [6:0] tag_w,tag_r;
    wire [207:0] geometry;
    wire [9:0] seam,end_a,end_b;
    wire [21:0] init_a,step_a,init_b,step_b;
    wire [8:0] gain_a,gain_b;
    wire [17:0] y_init_a,y_init_b;
    wire signed [17:0] y_step_a,y_step_b;
    assign {seam,init_a,step_a,init_b,step_b,gain_a,gain_b,end_a,end_b,
            y_init_a,y_step_a,y_init_b,y_step_b}=geometry;
    m0_cube_geometry lookup(frame_phase,geometry);
    wire signed [10:0] centered_row=$signed({1'b0,row,1'b1})-11'sd480;
    wire signed [18:0] y_scale=$signed({1'b0,(face?y_init_b:y_init_a)});
    wire signed [17:0] y_gradient=face?y_step_b:y_step_a;
    wire signed [31:0] initial_y_product=centered_row*y_scale;
    wire signed [31:0] step_y_product=centered_row*y_gradient;
    wire y_inside=sample_y>=0 && sample_y<32'sd31457280;
    wire [8:0] next_row=sample_y[24:16];
    wire [9:0] next_x=sample_position[21:12];
    wire need_sample=pixels_left!=0 && y_inside && next_row==source_row;
    // The controller delays valid even for an incomplete group, but does not
    // issue its SDRAM READ until the fourth request. Never stop mid-group.
    wire issue_ok=(need_sample || burst_count[1:0]!=0) &&
                  burst_count<BURST_SIZE && (burst_count==0 || address[7:0]!=0);
    wire keep_sample=need_sample && source_x==next_x;
    wire return_keep=Sdr_rd_en && outstanding!=0 && keep_tags[tag_r];
    wire [16:0] red=Sdr_rd_dout[31:24]*gain;
    wire [16:0] green=Sdr_rd_dout[23:16]*gain;
    wire [16:0] blue=Sdr_rd_dout[15:8]*gain;
    assign App_rd_en=state==SEND && issue_ok;
    assign App_rd_addr=address;
    assign O_rd_busy=state==SEND || state==DRAIN;
    assign read_finish=state==END_FRAME;
    always @(posedge mem_clk or posedge rst)begin
        if(rst)begin req_sync<=0;phase0<=0;phase1<=0;target0<=0;target1<=0;index0<=0;index1<=0;end
        else begin
            req_sync<={req_sync[1:0],read_req};phase0<=phase;phase1<=phase0;
            target0<=target_buffer;target1<=target0;index0<=read_addr_index;index1<=index0;
        end
    end
    always @(posedge mem_clk or posedge rst)begin
        if(rst)begin
            state<=IDLE;read_req_ack<=0;fifo_aclr<=1;frame_phase<=0;base_a<=0;base_b<=0;
            row<=0;source_row<=0;face<=0;source_x<=0;pixels_left<=0;
            sample_position<=0;sample_step<=0;sample_y<=0;y_step<=0;gain<=256;address<=0;
            burst_count<=0;outstanding<=0;guard<=0;render_valid<=0;render_data<=0;
            tag_w<=0;tag_r<=0;keep_tags<=0;
        end else begin
            render_valid<=return_keep;
            if(return_keep)render_data<={red[15:8],green[15:8],blue[15:8],8'd0};
            if(Sdr_rd_en && outstanding!=0)tag_r<=tag_r+1'b1;
            case({App_rd_en,(Sdr_rd_en && outstanding!=0)})
                2'b10:outstanding<=outstanding+1'b1;
                2'b01:outstanding<=outstanding-1'b1;
                default:outstanding<=outstanding;
            endcase
            case(state)
                IDLE:if(req_sync[2] && Sdr_init_done)state<=ACK;
                ACK:begin
                    read_req_ack<=1;fifo_aclr<=1;frame_phase<=phase1;row<=0;
                    outstanding<=0;render_valid<=0;tag_w<=0;tag_r<=0;
                    case(index1)
                        0:base_a<=read_addr_0;1:base_a<=read_addr_1;
                        2:base_a<=read_addr_2;3:base_a<=read_addr_3;
                    endcase
                    base_b<=target1?read_addr_1:read_addr_0;
                    if(!req_sync[2])begin
                        state<=SET_FACE;read_req_ack<=0;fifo_aclr<=0;face<=0;
                    end
                end
                SET_FACE:begin
                    if(!face && seam==0)face<=1;
                    else begin
                        sample_position<=face?{2'd0,init_b}:{2'd0,init_a};
                        sample_step<=face?step_b:step_a;gain<=face?gain_b:gain_a;
                        sample_y<=32'sd15728640+(initial_y_product>>>1);
                        y_step<=step_y_product>>>1;
                        pixels_left<=face?10'd640-seam:seam;state<=PREP;
                    end
                end
                PREP:begin
                    if(pixels_left==0)state<=NEXT_FACE;
                    else if(!y_inside)begin
                        if(wrusedw<FIFO_DEPTH-4)begin
                            render_valid<=1;render_data<=0;
                            pixels_left<=pixels_left-1'b1;sample_position<=sample_position+sample_step;
                            sample_y<=sample_y+y_step;
                        end
                    end else begin
                        source_x<={next_x[9:2],2'b00};source_row<=next_row;
                        address<=(face?base_b:base_a)+({12'd0,next_row}<<9)+({12'd0,next_row}<<7)+{next_x[9:2],2'b00};
                        burst_count<=0;tag_w<=0;tag_r<=0;state<=CHECK;
                    end
                end
                CHECK:if(wrusedw<FIFO_DEPTH-BURST_SIZE-4 && !App_wr_busy && !Sdr_busy && !Sdr_init_ref_vld)
                    state<=SEND;
                SEND:begin
                    if(App_rd_en)begin
                        keep_tags[tag_w]<=keep_sample;tag_w<=tag_w+1'b1;
                        source_x<=source_x+1'b1;address<=address+1'b1;burst_count<=burst_count+1'b1;
                        if(keep_sample)begin
                            sample_position<=sample_position+sample_step;sample_y<=sample_y+y_step;
                            pixels_left<=pixels_left-1'b1;
                        end
                    end else begin state<=DRAIN;guard<=0;end
                end
                DRAIN:begin
                    if(guard<12)guard<=guard+1'b1;
                    if(guard==12 && outstanding==0)state<=PREP;
                end
                NEXT_FACE:begin
                    if(!face && seam<640)begin face<=1;state<=SET_FACE;end
                    else if(row==479)state<=END_FRAME;
                    else begin row<=row+1'b1;face<=0;state<=SET_FACE;end
                end
                END_FRAME:state<=IDLE;
                default:state<=IDLE;
            endcase
        end
    end
endmodule

