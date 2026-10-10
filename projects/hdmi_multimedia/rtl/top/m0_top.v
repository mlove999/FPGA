`timescale 1ns/1ps
module top #(parameter DIAGNOSTIC=0,parameter DIRECT_MODE=0,parameter TRANSITION_DURATION=1)(
    input clk,input rst_n,input [3:0] key_col,output [3:0] key_row,
    output [7:0] led,output audio_pwm,
    output HDMI_CLK_P,output HDMI_D0_P,output HDMI_D1_P,output HDMI_D2_P,
    output sd_ncs,output sd_dclk,output sd_mosi,input sd_miso
);
    wire sdclk,memclk,memshift,pixelclk,serialclk,sys_lock,video_lock;
    sys_pll sys_pll_m0(.refclk(clk),.reset(~rst_n),.clk0_out(sdclk),
        .clk1_out(memclk),.clk2_out(memshift),.lock(sys_lock));
    video_pll video_pll_m0(.refclk(clk),.reset(~rst_n),.clk0_out(pixelclk),
        .clk1_out(serialclk),.lock(video_lock));
    wire arst=~rst_n|~sys_lock|~video_lock;
    wire rst_sd,rst_mem,rst_pixel,rst_serial;
    m0_reset_sync rs(sdclk,arst,rst_sd);
    m0_reset_sync rm(memclk,arst,rst_mem);
    m0_reset_sync rp(pixelclk,arst,rst_pixel);
    m0_reset_sync rt(serialclk,arst,rst_serial);
    wire next_n,auto_n;
    m0_keyboard keyboard(sdclk,rst_sd,key_col,key_row,next_n,auto_n);
    wire sd_ready,sec_req,sec_valid,sec_end;
    wire card_ncs,card_dclk,card_mosi;
    assign sd_ncs=DIAGNOSTIC?1'b1:card_ncs;
    assign sd_dclk=DIAGNOSTIC?1'b1:card_dclk;
    assign sd_mosi=DIAGNOSTIC?1'b1:card_mosi;
    wire [31:0] sec_addr;
    wire [7:0] sec_data;
    sd_card_top #(.SPI_HIGH_SPEED_DIV(0)) card(
        .clk(sdclk),.rst(rst_sd),.SD_nCS(card_ncs),.SD_DCLK(card_dclk),.SD_MOSI(card_mosi),.SD_MISO(sd_miso),
        .sd_init_done(sd_ready),.sd_sec_read(sec_req),.sd_sec_read_addr(sec_addr),
        .sd_sec_read_data(sec_data),.sd_sec_read_data_valid(sec_valid),.sd_sec_read_end(sec_end),
        .sd_sec_write(1'b0),.sd_sec_write_addr(32'd0),.sd_sec_write_data(8'd0),
        .sd_sec_write_data_req(),.sd_sec_write_end());
    wire scan_start,scan_done,load_start,reader_ready,source_done;
    wire [2:0] image_count;
    wire [1:0] load_index,write_index;
    wire [3:0] reader_error,status;
    wire write_req,write_ack,pixel_valid,pixel_ready;
    reg write_ack_meta,write_ack_sd;
    always @(posedge sdclk or posedge rst_sd)
        if(rst_sd)begin write_ack_meta<=0;write_ack_sd<=0;end
        else begin write_ack_meta<=write_ack;write_ack_sd<=write_ack_meta;end
    wire [23:0] pixel_data;
    m0_fat32_bmp files(
        .clk(sdclk),.rst(rst_sd),.sd_init_done(sd_ready),.scan_start(scan_start && !DIAGNOSTIC),
        .scan_done(scan_done),.image_count(image_count),.load_start(load_start),.load_index(load_index),
        .ready(reader_ready),.source_done(source_done),.error_code(reader_error),
        .write_req(write_req),.write_req_ack(write_ack_sd),.pixel_valid(pixel_valid),.pixel(pixel_data),.pixel_ready(pixel_ready),
        .sec_req(sec_req),.sec_addr(sec_addr),.sec_data(sec_data),.sec_valid(sec_valid),.sec_end(sec_end));
    wire commit_req,commit_buf,commit_ack,display_buf,display_valid,auto_enabled;
    wire target_buffer,transition_active,read_underflow;
    wire [7:0] cube_phase;
    wire frame_written;
    reg finish_toggle;
    always @(posedge memclk or posedge rst_mem)
        if(rst_mem)finish_toggle<=0;
        else if(frame_written)finish_toggle<=~finish_toggle;
    m0_player_control #(.CLOCK_HZ(25000000),.AUTO_DEFAULT(1)) control(
        .clk(sdclk),.rst(rst_sd),.key_next(next_n),.key_auto(auto_n),.sd_ready(sd_ready),
        .reader_ready(reader_ready),.scan_done(scan_done),.count(image_count),.source_done(source_done),
        .reader_error(reader_error),.write_finish_toggle(finish_toggle),.commit_ack(commit_ack),
        .scan_start(scan_start),.load_start(load_start),.load_index(load_index),.write_index(write_index),
        .commit_toggle(commit_req),.commit_buf(commit_buf),.auto_enabled(auto_enabled),.status(status));
    wire hs0,vs0,de0,hs,vs,de,read_req,read_ack,read_en;
    reg [2:0] read_req_delay;
    always @(posedge pixelclk or posedge rst_pixel)
        if(rst_pixel)read_req_delay<=0;
        else read_req_delay<={read_req_delay[1:0],read_req};
    reg read_ack_meta,read_ack_pixel;
    always @(posedge pixelclk or posedge rst_pixel)
        if(rst_pixel)begin read_ack_meta<=0;read_ack_pixel<=0;end
        else begin read_ack_meta<=read_ack;read_ack_pixel<=read_ack_meta;end
    video_timing_data timing(.video_clk(pixelclk),.rst(rst_pixel),.read_req(read_req),
        .read_req_ack(read_ack_pixel),.hs(hs0),.vs(vs0),.de(de0));
    m0_cube_transition commit(.clk(pixelclk),.rst(rst_pixel),.vs(vs0),
        .request_toggle(commit_req),.request_buf(commit_buf),.direct_mode(DIRECT_MODE!=0),
        .duration(TRANSITION_DURATION[1:0]),.ack_toggle(commit_ack),.buffer(display_buf),
        .valid(display_valid),.target_buffer(target_buffer),.active(transition_active),
        .phase(cube_phase));
    wire [31:0] read_data;wire read_data_valid;
    wire [23:0] rgb,photo_rgb;wire photo_hs,photo_vs,photo_de;
    m0_photo_output delay_video(.video_clk(pixelclk),.rst(rst_pixel),.read_en(read_en),.read_data(read_data[31:8]),
        .read_data_valid(read_data_valid),
        .hs(hs0),.vs(vs0),.de(de0),.hs_r(hs),.vs_r(vs),.de_r(de),.vout_data(rgb));
    assign photo_hs=hs;assign photo_vs=vs;assign photo_de=de;assign photo_rgb=rgb;
    wire mem_ready,refresh,busy,rd_en,wr_en,rd_valid;
    wire [20:0] rd_addr,wr_addr;
    wire [31:0] wr_data,rd_data;
    wire [3:0] wr_dm;
    generate if(!DIAGNOSTIC) begin : framebuffer
    frame_read_write #(.WRITE_V_FLIP(1),.FRAME_WIDTH(640),.FRAME_HEIGHT(480)) frames(
        .mem_clk(memclk),.rst(rst_mem),.Sdr_init_done(mem_ready),.Sdr_init_ref_vld(refresh),.Sdr_busy(busy),
        .App_rd_en(rd_en),.App_rd_addr(rd_addr),.Sdr_rd_en(rd_valid),.Sdr_rd_dout(rd_data),
        .read_clk(pixelclk),.read_req(read_req_delay[2]),.read_req_ack(read_ack),.read_finish(),
        .read_addr_0(21'd0),.read_addr_1(21'd307200),.read_addr_2(21'd0),.read_addr_3(21'd0),
        .phase(cube_phase),.target_buffer(target_buffer),.read_underflow(read_underflow),
        .read_data_valid(read_data_valid),
        .read_addr_index({1'b0,display_buf}),.read_len(21'd307200),.read_en(read_en && display_valid),.read_data(read_data),
        .App_wr_en(wr_en),.App_wr_addr(wr_addr),.App_wr_din(wr_data),.App_wr_dm(wr_dm),
        .write_clk(sdclk),.write_req(write_req),.write_req_ack(write_ack),.write_finish(frame_written),
        .write_addr_0(21'd0),.write_addr_1(21'd307200),.write_addr_2(21'd0),.write_addr_3(21'd0),
        .write_addr_index(write_index),.write_len(21'd307200),.write_en(pixel_valid),
        .write_data({pixel_data,8'd0}),.write_ready(pixel_ready));
    sdram memory(.Clk(memclk),.Clk_sft(memshift),.Rst(rst_mem),.Sdr_init_done(mem_ready),
        .Sdr_init_ref_vld(refresh),.Sdr_busy(busy),.App_wr_en(wr_en),.App_wr_addr(wr_addr),
        .App_wr_dm(wr_dm),.App_wr_din(wr_data),.App_rd_en(rd_en),.App_rd_addr(rd_addr),
        .Sdr_rd_en(rd_valid),.Sdr_rd_dout(rd_data));
    end else begin : no_framebuffer
        assign mem_ready=0;assign refresh=0;assign busy=0;assign rd_valid=0;assign rd_data=0;
        assign read_ack=0;assign write_ack=0;assign pixel_ready=0;assign frame_written=0;
        assign read_data=0;assign read_data_valid=0;assign read_underflow=0;assign rd_en=0;assign wr_en=0;assign rd_addr=0;assign wr_addr=0;
        assign wr_data=0;assign wr_dm=0;
    end endgenerate
    wire axis_user,axis_valid,axis_last,axis_ready,video_locked;
    wire [23:0] axis_data;
    video_rgb_to_axis_640x480 axis(.I_clk(pixelclk),.I_rst(rst_pixel),.I_vs(photo_vs),.I_de(photo_de),
        .I_rgb(display_valid?photo_rgb:24'd0),.O_video_user(axis_user),.O_video_valid(axis_valid),
        .O_video_last(axis_last),.O_video_data(axis_data));
    wire audio_valid,acr_valid;
    wire [23:0] pcm;
    m0_audio audio(pixelclk,rst_pixel,display_valid||DIAGNOSTIC,audio_valid,pcm,audio_pwm,acr_valid);
    wire [9:0] ch0,ch1,ch2,chclk;
    tri1 unused_ddc_sda;
    // Manual describes EDID as an explicitly triggered independent interface.
    // No trigger is issued because the M0 connector has no FPGA DDC wiring.
    hdmi_1_4b_transmitter_core_wrapper #(.DEVICE("EG"),
        .HTOTAL(800),.HSA(96),.HFP(16),.HBP(48),.HACTIVE(640),
        .VTOTAL(525),.VSA(2),.VFP(10),.VBP(33),.VACTIVE(480),.VIDEO_VIC(1),
        .VIDEO_TPG(DIAGNOSTIC?"Enable":"Disable"),.VIDEO_FORMAT("RGB"),
        .AUDIO_SAMPLE_RATE("48K"),.IIC_SCL_DIV(250)) hdmi(
        .I_pixel_clk(pixelclk),.I_rst(rst_pixel),.I_edid_read_trig(1'b0),
        .O_edid_read_valid(),.O_edid_read_data(),
        .I_axis_s_user(DIAGNOSTIC?1'b0:axis_user),.I_axis_s_valid(DIAGNOSTIC?1'b0:axis_valid),.I_axis_s_last(DIAGNOSTIC?1'b0:axis_last),
        .I_axis_s_data(DIAGNOSTIC?24'd0:axis_data),.O_axis_s_ready(axis_ready),
        .I_audio_valid(audio_valid),.I_audio_left_data(pcm),.I_audio_right_data(pcm),
        .I_acr_valid(acr_valid),.I_acr_cts(20'd25000),.I_acr_n(20'd6144),
        .O_video_locked(video_locked),.O_ddc_scl(),.IO_ddc_sda(unused_ddc_sda),
        .O_ch0_tmds_data(ch0),.O_ch1_tmds_data(ch1),.O_ch2_tmds_data(ch2),.O_clk_tmds_data(chclk));
    hdmi_phy_wrapper #(.DEVICE("EG")) phy(.I_pixel_clk(pixelclk),.I_serial_clk(serialclk),.I_rst(rst_serial),
        .I_tmds_channel_0(ch0),.I_tmds_channel_1(ch1),.I_tmds_channel_2(ch2),.I_tmds_channel_clk(chclk),
        .O_tmds_ch0_p(HDMI_D0_P),.O_tmds_ch1_p(HDMI_D1_P),.O_tmds_ch2_p(HDMI_D2_P),.O_tmds_clk_p(HDMI_CLK_P));
    // LEDs are indicators only; synchronize statuses into the 50MHz domain.
    reg [7:0] led0,led1;
    wire [7:0] status_bus=DIAGNOSTIC?{video_lock,sys_lock,6'b000001}:
        {video_locked,display_valid,auto_enabled,sd_ready,(read_underflow?4'd12:status)};
    always @(posedge clk or negedge rst_n)
        if(!rst_n)begin led0<=0;led1<=0;end
        else begin led0<=status_bus;led1<=led0;end
    assign led=led1;
endmodule

