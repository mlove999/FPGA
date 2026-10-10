`timescale 1ns/1ps
// Exercise the actual reader, writer, both real FIFOs and the write tail guard.
// Load B while displaying A, not an artificial busy signal alone.
module tb_framebuffer_rw;
    reg pc=0,mc=0,rst=1,req=0,de=0,wreq=0,we=0;
    always #20 pc=~pc;always #12.5 mc=~mc;
    wire ack,finish,wa,wfinish,ready,rd,wr,rv;
    wire [20:0] ra,wa_addr;wire [31:0] wd,data;wire [3:0] dm;
    wire fifo_valid,underflow,re,hs,vs,deo;wire [23:0] rgb;
    reg [31:0] input_data=0;
    reg [13:0] returns=0;reg [31:0] pipe[0:13];
    frame_read_write #(.WRITE_V_FLIP(0)) dut(
        .rst(rst),.mem_clk(mc),.Sdr_init_done(1'b1),.Sdr_init_ref_vld(1'b0),.Sdr_busy(1'b0),
        .App_rd_en(rd),.App_rd_addr(ra),.Sdr_rd_en(returns[13]),.Sdr_rd_dout(pipe[13]),
        .read_clk(pc),.read_req(req),.read_req_ack(ack),.read_finish(finish),
        .read_addr_0(21'd0),.read_addr_1(21'd307200),.read_addr_2(21'd0),.read_addr_3(21'd0),
        .read_addr_index(2'd0),.read_len(21'd307200),.phase(8'd0),.target_buffer(1'b1),
        .read_underflow(underflow),.read_data_valid(fifo_valid),.read_en(re),.read_data(data),
        .App_wr_en(wr),.App_wr_addr(wa_addr),.App_wr_din(wd),.App_wr_dm(dm),
        .write_clk(pc),.write_req(wreq),.write_req_ack(wa),.write_finish(wfinish),
        .write_addr_0(21'd0),.write_addr_1(21'd307200),.write_addr_2(21'd0),.write_addr_3(21'd0),
        .write_addr_index(2'd1),.write_len(21'd8192),.write_en(we),.write_data(input_data),.write_ready(ready));
    m0_photo_output output_video(pc,rst,re,data[31:8],fifo_valid,1'b0,1'b1,de,hs,vs,deo,rgb);
    function [23:0] pattern(input integer addr);
        pattern={8'(addr%640),8'((addr%307200)/640),8'(addr>=307200?8'hd7:8'h39)};
    endfunction
    integer writes=0,last_write=-100,tick=0,seen=0;reg wrote_all=0;reg [23:0] expected_rgb;
    always @(posedge mc)begin
        if(rst)begin returns<=0;writes=0;tick=0;end
        else begin
            tick=tick+1;returns<={returns[12:0],rd};pipe[0]<={pattern(ra),8'd0};
            for(integer n=1;n<14;n=n+1)pipe[n]<=pipe[n-1];
            if(rd && wr)$fatal(1,"simultaneous SDRAM read and write");
            if(rd && tick-last_write<16)$fatal(1,"read inside write tail guard");
            if(wr)begin
                if(returns!=0)$fatal(1,"write while read data outstanding");
                if(wa_addr!=307200+writes || wd!={pattern(wa_addr),8'd0})$fatal(1,"write FIFO/address mismatch n=%0d addr=%0d data=%h",writes,wa_addr,wd);
                writes=writes+1;last_write=tick;
            end
            if(wfinish)begin if(writes!=8192)$fatal(1,"incomplete target load");wrote_all=1;end
        end
    end
    always @(negedge pc)if(!rst)begin
        if(underflow)$fatal(1,"underflow while loading next image");
        if(deo)begin
            expected_rgb={8'(seen%640),8'(seen/640),8'h39};
            if(rgb!==expected_rgb)$fatal(1,"loading B leaked into display A pixel=%0d RGB=%h expected=%h",seen,rgb,expected_rgb);
            seen=seen+1;
        end
    end
    initial begin
        repeat(8)@(negedge pc);rst=0;repeat(8)@(negedge pc);req=1;
        wait(ack);@(negedge pc);req=0;wait(!ack);repeat(26000)@(negedge pc);
        for(integer row=0;row<480;row=row+1)begin de=1;repeat(640)@(negedge pc);de=0;repeat(160)@(negedge pc);end
        repeat(40)@(negedge pc);
        if(seen!=307200||!wrote_all)$fatal(1,"incomplete test");
        $display("PASS actual frame read/write: B loaded while A displayed, real FIFOs, no overlap, >=16-cycle write tail, exact output, no stale B or underflow");$finish;
    end
    initial begin
        wait(seen>=6400);@(negedge pc);wreq=1;wait(wa);@(negedge pc);wreq=0;wait(!wa);
        repeat(8)@(negedge pc);
        for(integer n=0;n<8192;n=n+1)begin
            while(!ready)@(negedge pc);
            input_data={pattern(307200+n),8'd0};we=1;@(negedge pc);we=0;repeat(3)@(negedge pc);
        end
    end
    initial begin #25000000;$fatal(1,"RW timeout");end
endmodule
