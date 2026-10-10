`timescale 1ns/1ps
// Production frame cadence and FIFO, no reset between animated buffer handoffs.
// Encrypted SDRAM is represented only at its ordered application interface.
module tb_cube_live;
    reg pc=0,mc=0,sc=0,rst=1;
    always #20 pc=~pc;
    always #12.5 mc=~mc;
    always #19.7 sc=~sc;
    reg request=0,request_buf=0,direct=0;
    wire read_req,read_ack,commit_ack,buffer,valid,target,active;
    wire [7:0] phase;
    wire hs0,vs0,de0,hs1,vs1,de1,read_en;
    wire [23:0] rgb;
    reg [2:0] req_delay=0;reg ack_meta=0,ack_pixel=0;
    always @(posedge pc or posedge rst)
        if(rst)begin req_delay<=0;ack_meta<=0;ack_pixel<=0;end
        else begin req_delay<={req_delay[1:0],read_req};ack_meta<=read_ack;ack_pixel<=ack_meta;end
    video_timing_data timing(pc,rst,read_req,ack_pixel,hs0,vs0,de0);
    m0_cube_transition animation(pc,rst,vs0,request,request_buf,direct,2'd1,
        commit_ack,buffer,valid,target,active,phase);
    wire app_rd,reader_busy,clear,finish,render_valid;wire [20:0] address;
    wire [31:0] fifo_data,render_data;wire [11:0] used;wire fifo_valid;wire empty,full;
    reg [13:0] returned=0;reg [31:0] data_pipe[0:13];
    reg refresh=0,writer_busy=0;integer mc_ticks=0,stall=0;
    m0_cube_reader reader(.rst(rst),.mem_clk(mc),.Sdr_init_done(1'b1),
        .Sdr_init_ref_vld(refresh),.Sdr_busy(refresh),.Sdr_rd_en(returned[13]),
        .Sdr_rd_dout(data_pipe[13]),.render_valid(render_valid),.render_data(render_data),
        .App_wr_busy(writer_busy),.O_rd_busy(reader_busy),.App_rd_en(app_rd),.App_rd_addr(address),
        .read_req(req_delay[2]),.read_req_ack(read_ack),.read_finish(finish),
        .read_addr_0(21'd0),.read_addr_1(21'd307200),.read_addr_2(21'd0),.read_addr_3(21'd0),
        .read_addr_index({1'b0,buffer}),.read_len(21'd307200),.fifo_aclr(clear),
        .phase(phase),.target_buffer(target),.wrusedw({1'b0,used}));
    rfifo_32_32_512 #(.ADDR_WIDTH_W(12),.ADDR_WIDTH_R(12),.AL_FULL_NUM(4093)) fifo(.rst(clear),.clkw(mc),.clkr(pc),.we(render_valid),
        .di(render_data),.re(read_en && valid),.dout(fifo_data),
        .valid(fifo_valid),.empty_flag(empty),.full_flag(full),.wrusedw(used));
    m0_photo_output delay(pc,rst,read_en,fifo_data[31:8],fifo_valid,hs0,vs0,de0,hs1,vs1,de1,rgb);

    // Hardware command interface is BL4, not arbitrary single-word RAM.
    reg vendor_prev=0;integer vendor_words=0;
    always @(posedge mc)begin
        if(rst)begin vendor_prev=0;vendor_words=0;end
        else begin
            if(app_rd)begin
                if(!vendor_prev)begin
                    if(address[1:0]!=0)$fatal(1,"unaligned BL4 batch addr=%0d",address);
                    vendor_words=0;
                end
                vendor_words=vendor_words+1;
            end else if(vendor_prev && (vendor_words%4!=0))
                $fatal(1,"incomplete BL4 batch words=%0d",vendor_words);
            vendor_prev=app_rd;
        end
    end
    function [23:0] pattern(input integer a);
        integer xx,yy,bb;
        begin bb=a/307200;xx=a%640;yy=(a%307200)/640;
            pattern={8'(xx^yy),8'(yy*3+xx/256),8'(bb?8'hd7:8'h39)};
        end
    endfunction
    integer rendered=0,raw_reads=0;
    always @(posedge mc)begin
        if(rst)begin returned<=0;rendered=0;raw_reads=0;end
        else begin
            mc_ticks=mc_ticks+1;returned<={returned[12:0],app_rd};
            data_pipe[0]<={pattern(address),8'd0};
            for(integer i=1;i<14;i=i+1)data_pipe[i]<=data_pipe[i-1];
            if(clear)begin
                if(returned[13])$fatal(1,"frame reset with outstanding data");
                rendered=0;raw_reads=0;
            end
            if(app_rd)begin
                if(address>=614400)$fatal(1,"frame allocation exceeded");
                raw_reads=raw_reads+1;
            end
            if(render_valid)begin
                if(full)$fatal(1,"FIFO overflow");rendered=rendered+1;
            end
            if(finish && rendered!=307200)$fatal(1,"incomplete rendered frame %0d",rendered);
        end
    end
    always @(negedge mc)begin
        if(stall>0)begin stall=stall-1;writer_busy=1;end
        else begin writer_busy=0;if(!reader_busy && mc_ticks%3000<2)stall=256;end
        refresh=!reader_busy && mc_ticks%1250<12;
    end
    real p,t,c,s,left,face_edge,motion,eased_angle;
    integer va,vb,dva,dvb,sy,yp;integer seam,ia,ib,sa,sb,ga,gb;
    task configure(input integer ph);
        begin
            p=ph/120.0;
            if(p<0.15)motion=p*p/(0.3*0.85);
            else if(p>0.85)motion=1.0-(1.0-p)*(1.0-p)/(0.3*0.85);
            else motion=(p-0.075)/0.85;
            t=$acos((1.0-2.0*motion)/$sqrt(2.0))-0.7853981633974483;
            eased_angle=t/1.5707963267948966;c=$cos(t);s=$sin(t);
            left=320.0-320.0*(c+s);face_edge=320.0+320.0*(c-s);
            seam=$rtoi($ceil(face_edge-0.5));if(seam<0)seam=0;if(seam>640)seam=640;
            ia=seam?$rtoi((0.5-left)/c*4096.0+0.5):0;sa=seam?$rtoi(4096.0/c+0.5):0;
            ib=(seam<640)?$rtoi((seam+0.5-face_edge)/s*4096.0+0.5):0;
            sb=(seam<640)?$rtoi(4096.0/s+0.5):0;
            if(seam>1 && ia+(seam-1)*sa>=2621440)sa=(2621439-ia)/(seam-1);
            if(640-seam>1 && ib+(639-seam)*sb>=2621440)sb=(2621439-ib)/(639-seam);
            ga=$rtoi(256.0*(1.0-eased_angle**3)+0.5);
            gb=$rtoi(256.0*(1.0-(1.0-eased_angle)**3)+0.5);
            va=$rtoi((9600.0-320.0*c-(ia/4096.0-320.0)*s)/9280.0*65536.0+0.5);
            vb=$rtoi((9600.0-320.0*s-(320.0-ib/4096.0)*c)/9280.0*65536.0+0.5);
            dva=-$rtoi(s*sa/4096.0/9280.0*65536.0+0.5);
            dvb=$rtoi(c*sb/4096.0/9280.0*65536.0+0.5);
        end
    endtask
    integer pixels=0,frames=0,anim_frames=0,animations=0,expected_phase=0;
    integer px,py,source_addr,tex_x,gain;
    reg prev_vs=0,was_active=0,checking=0;
    reg [23:0] raw,want_rgb;reg [7:0] held_phase;reg held_buffer,held_target,held_active;
    always @(negedge pc)begin
        if(rst)begin prev_vs=0;pixels=0;frames=0;was_active=0;checking=0;end
        else begin
            if(prev_vs && !vs1)begin
                if(checking && pixels!=307200)$fatal(1,"display frame has %0d pixels",pixels);
                pixels=0;checking=valid;
                held_phase=phase;held_buffer=buffer;held_target=target;held_active=active;configure(phase);
                if(active)begin
                    if(!was_active)begin expected_phase=0;anim_frames=0;end
                    else expected_phase=expected_phase+2;
                    if(phase!=expected_phase || commit_ack==request)$fatal(1,"phase or early ACK");
                    anim_frames=anim_frames+1;
                end else if(was_active)begin
                    if(expected_phase!=118 || anim_frames!=60 || buffer!=request_buf || phase!=0 || commit_ack!=request)
                        $fatal(1,"terminal frame or ownership mismatch");
                    animations=animations+1;
                end
                was_active=active;
            end
            prev_vs=vs1;
            if(checking && de1)begin
                if({phase,buffer,target,active}!=={held_phase,held_buffer,held_target,held_active})
                    $fatal(1,"parameters changed during visible frame");
                px=pixels%640;py=pixels/640;
                if(px<seam)begin tex_x=(ia+px*sa)/4096;gain=ga;source_addr=held_buffer*307200+py*640+tex_x;end
                else begin tex_x=(ib+(px-seam)*sb)/4096;gain=gb;source_addr=held_target*307200+py*640+tex_x;end
                if(px<seam)yp=15728640+(((2*py+1-480)*va)>>>1)+px*(((2*py+1-480)*dva)>>>1);
                else yp=15728640+(((2*py+1-480)*vb)>>>1)+(px-seam)*(((2*py+1-480)*dvb)>>>1);
                sy=yp>>>16;source_addr=(px<seam?held_buffer:held_target)*307200+sy*640+tex_x;
                raw=(sy<0||sy>=480)?24'd0:pattern(source_addr);
                want_rgb={8'(raw[23:16]*gain/256),8'(raw[15:8]*gain/256),8'(raw[7:0]*gain/256)};
                if(rgb!==want_rgb)$fatal(1,"display frame=%0d phase=%0d xy=%0d,%0d got=%h want=%h",frames,phase,px,py,rgb,want_rgb);
                pixels=pixels+1;
                if(pixels==307200)begin
                    frames=frames+1;
                    if(active || frames<=2)$display("CHECK cube live frame=%0d phase=%0d seam=%0d raw=%0d",frames,held_phase,seam,raw_reads);
                end
            end
            if(valid && read_en && empty)$fatal(1,"live FIFO underflow frame=%0d phase=%0d",frames,phase);
        end
    end
    integer terminal_count;
    initial begin
        repeat(8)@(negedge sc);rst=0;repeat(200)@(negedge sc);request=1;
        wait(commit_ack==request);wait(frames>=2);
        @(negedge sc);request_buf=1;request=0;
        wait(active);wait(!active && commit_ack==request);terminal_count=frames;wait(frames>terminal_count);
        @(negedge sc);request_buf=0;request=1;
        wait(active);wait(!active && commit_ack==request);terminal_count=frames;wait(frames>terminal_count);
        @(negedge sc);direct=1;request_buf=1;request=0;
        wait(commit_ack==request);terminal_count=frames;wait(frames>terminal_count);
        if(buffer!=1 || animations!=2)$fatal(1,"final handoff mismatch");
        $display("PASS continuous cube timing: 120 animated full frames, both buffer handoffs, exact RGB, endpoint ACK, direct mode, no reset/tearing/underflow");$finish;
    end
    // Keep each delay below the simulator's signed 32-bit unsized limit.
    initial begin repeat(2300) #1000000;$fatal(1,"live cube timeout frames=%0d phase=%0d",frames,phase);end
endmodule


