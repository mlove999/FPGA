`timescale 1ns/1ps
module tb_cube_bl4;
    reg pc=0,mc=0,rst=1,req=0,de=0;
    always #20 pc=~pc;always #12.5 mc=~mc;
    reg [7:0] phase=0;reg source=0,target=1;
    wire ack,finish,clear,busy,en,render_valid;wire [20:0] address;
    wire [31:0] render_data,fifo_data;wire empty,full;wire [11:0] used;wire fifo_valid;
    wire read_en,hs,vs,deo;wire [23:0] rgb;
    reg ret_valid=0;reg [31:0] ret_data=0;
    integer qp=0,qr=0,group_n=0,group_start=0,group_slot=0;
    integer due[0:2047];reg [31:0] qdata[0:2047];reg complete[0:2047];
    reg model_prev=0;integer model_clock=0;
    // Model matches command trace: READ only at fourth app beat, BL4 wraps
    // low two column bits; partial groups still have delayed app-valid but stale DQ.
    always @(posedge mc)begin
        if(rst)begin qp=0;qr=0;group_n=0;model_prev=0;ret_valid<=0;ret_data<=0;end
        else begin
            model_clock=model_clock+1;ret_valid<=0;
            if(en)begin
                if(!model_prev)begin group_n=0;end
                if(group_n==0)begin group_start=address;group_slot=qp;end
                due[qp%2048]=model_clock+14;complete[qp%2048]=0;qp=qp+1;
                group_n=group_n+1;
                if(group_n==4)begin
                    for(integer j=0;j<4;j=j+1)begin
                        qdata[(group_slot+j)%2048]={pattern((group_start&~3)|((group_start+j)&3)),8'd0};
                        complete[(group_slot+j)%2048]=1;
                    end
                    group_n=0;
                end
            end
            if(qr<qp && model_clock>=due[qr%2048])begin
                ret_valid<=1;
                if(complete[qr%2048])ret_data<=qdata[qr%2048];
                qr=qr+1;
            end
            model_prev=en;
        end
    end
    reg refresh=0,writer_busy=0;integer stall=0,ticks=0;
    m0_cube_reader dut(.rst(rst),.mem_clk(mc),.Sdr_init_done(1'b1),.Sdr_init_ref_vld(refresh),
        .Sdr_busy(refresh),.Sdr_rd_en(ret_valid),.Sdr_rd_dout(ret_data),.App_wr_busy(writer_busy),
        .O_rd_busy(busy),.App_rd_en(en),.App_rd_addr(address),.read_req(req),.read_req_ack(ack),
        .read_finish(finish),.read_addr_0(21'd0),.read_addr_1(21'd307200),.read_addr_2(21'd0),.read_addr_3(21'd0),
        .read_addr_index({1'b0,source}),.read_len(21'd307200),.fifo_aclr(clear),.phase(phase),
        .target_buffer(target),.wrusedw({1'b0,used}),.render_valid(render_valid),.render_data(render_data));
    rfifo_32_32_512 #(.ADDR_WIDTH_W(12),.ADDR_WIDTH_R(12),.AL_FULL_NUM(4093)) fifo(.rst(clear),.clkw(mc),.clkr(pc),.we(render_valid),.di(render_data),
        .re(read_en),.dout(fifo_data),.valid(fifo_valid),.empty_flag(empty),.full_flag(full),.wrusedw(used));
    m0_photo_output delay(pc,rst,read_en,fifo_data[31:8],fifo_valid,1'b0,1'b1,de,hs,vs,deo,rgb);

    function [23:0] pattern(input integer a);
        integer xx,yy,bb;
        begin xx=a%640;yy=(a%307200)/640;bb=a/307200;
            pattern={8'(xx),8'(yy),8'(bb?8'hd7:8'h39)};
        end
    endfunction
    real p,t,c,s,left,face_edge,motion,eased_angle;
    integer va,vb,dva,dvb,sy,yp;integer seam,ia,ib,sa,sb,ga,gb,rendered=0,seen=0,raw_reads=0,x,y,tex_x,exact_x,a,gain;
    reg [23:0] raw,want;reg checking=0,prev_en=0;reg [20:0] prev_addr;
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
            ia=seam?$rtoi((0.5-left)/c*4096.0+0.5):0;
            sa=seam?$rtoi(4096.0/c+0.5):0;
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
    task expected(input integer n,output reg [23:0] value);
        begin
            x=n%640;y=n/640;
            if(x<seam)begin tex_x=(ia+x*sa)/4096;gain=ga;a=source*307200+y*640+tex_x;exact_x=$rtoi((x+0.5-left)/c);end
            else begin tex_x=(ib+(x-seam)*sb)/4096;gain=gb;a=target*307200+y*640+tex_x;exact_x=$rtoi((x+0.5-face_edge)/s);end
            if(tex_x<0 || tex_x>639 || tex_x-exact_x>1 || exact_x-tex_x>1)$fatal(1,"geometry error phase=%0d x=%0d uv=%0d real=%0d",phase,x,tex_x,exact_x);
            if(x<seam)yp=15728640+(((2*y+1-480)*va)>>>1)+x*(((2*y+1-480)*dva)>>>1);
            else yp=15728640+(((2*y+1-480)*vb)>>>1)+(x-seam)*(((2*y+1-480)*dvb)>>>1);
            sy=yp>>>16;a=(x<seam?source:target)*307200+sy*640+tex_x;
            raw=(sy<0||sy>=480)?24'd0:pattern(a);value={8'(raw[23:16]*gain/256),8'(raw[15:8]*gain/256),8'(raw[7:0]*gain/256)};
        end
    endtask
    always @(posedge mc)begin
        if(rst)begin raw_reads=0;rendered=0;prev_en=0;end
        else begin
            ticks=ticks+1;
            if(en)begin
                if(address>=614400)$fatal(1,"outside two frame allocations");
                if(prev_en && (address!=prev_addr+1 || address[20:8]!=prev_addr[20:8]))$fatal(1,"noncontiguous batch/page crossing");
                raw_reads=raw_reads+1;
            end
            prev_en=en;prev_addr=address;
            if(render_valid)begin
                expected(rendered,want);
                if(render_data[31:8]!==want)$fatal(1,"renderer phase=%0d n=%0d got=%h want=%h",phase,rendered,render_data[31:8],want);
                if(full)$fatal(1,"FIFO full");rendered=rendered+1;
            end
        end
    end
    always @(negedge mc)begin
        if(stall>0)begin stall=stall-1;writer_busy=1;end
        else begin writer_busy=0;if(!busy && ticks%3000<2)stall=256;end
        refresh=!busy && ticks%1250<12;
    end
    always @(negedge pc)begin
        if(checking && read_en && empty)$fatal(1,"underflow phase=%0d pixel=%0d",phase,seen);
        if(checking && deo)begin
            expected(seen,want);if(rgb!==want)$fatal(1,"RGB phase=%0d n=%0d got=%h want=%h",phase,seen,rgb,want);
            seen=seen+1;
        end
    end
    integer phases[0:4]='{4,17,60,103,116};
    initial begin
        for(integer k=0;k<5;k=k+1)begin
            rst=1;req=0;de=0;checking=0;repeat(8)@(negedge pc);rst=0;
            phase=phases[k];source=k%2;target=~source;configure(phase);seen=0;
            repeat(8)@(negedge pc);req=1;wait(ack);@(negedge pc);req=0;wait(!ack);
            repeat(26000)@(negedge pc);checking=1;
            for(integer row=0;row<480;row=row+1)begin de=1;repeat(640)@(negedge pc);de=0;repeat(160)@(negedge pc);end
            repeat(40)@(negedge pc);
            if(seen!=307200||rendered!=307200)$fatal(1,"counts %0d %0d",seen,rendered);
            $display("PASS cube full frame phase=%0d seam=%0d reads=%0d: 307200 exact pixels, bounded full-res UV, fade, no underflow",phase,seam,raw_reads);
        end
        $display("PASS cube BL4: adjacent Y-rotated faces, full-resolution mapping, gains, page boundaries, buffer directions and stalls");$finish;
    end
    initial begin #300000000;$fatal(1,"cube stream timeout");end
endmodule



