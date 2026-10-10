`timescale 1ns/1ps
module m0_player_control #(parameter CLOCK_HZ=100000000,parameter AUTO_SECONDS=5,parameter AUTO_DEFAULT=0)(
    input clk,input rst,input key_next,input key_auto,
    input sd_ready,input reader_ready,input scan_done,input [2:0] count,
    input source_done,input [3:0] reader_error,input write_finish_toggle,
    input commit_ack,
    output reg scan_start,output reg load_start,output reg [1:0] load_index,
    output [1:0] write_index,output reg commit_toggle,output reg commit_buf,
    output reg auto_enabled,output reg [3:0] status
);
    wire next_press,auto_press;
    key_press_debounce #(.CLK_FREQ_HZ(CLOCK_HZ)) nkey(clk,rst,key_next,next_press);
    key_press_debounce #(.CLK_FREQ_HZ(CLOCK_HZ)) akey(clk,rst,key_auto,auto_press);
    reg [2:0] finish_sync,ack_sync;
    reg source_seen,finish_seen,scanned,pending;
    reg [2:0] state;
    reg [1:0] shown;
    reg write_buf;
    reg [31:0] timer;
    reg [31:0] watchdog;
    wire finished=finish_sync[2]^finish_sync[1];
    wire [1:0] next_index=(shown+1>=count)?0:shown+1'b1;
    assign write_index={1'b0,write_buf};
    always @(posedge clk or posedge rst)begin
        if(rst)begin
            scan_start<=0;load_start<=0;load_index<=0;commit_toggle<=0;commit_buf<=0;
            finish_sync<=0;ack_sync<=0;source_seen<=0;finish_seen<=0;scanned<=0;pending<=0;
            state<=0;shown<=0;write_buf<=0;timer<=0;watchdog<=0;auto_enabled<=AUTO_DEFAULT;status<=0;
        end else begin
            finish_sync<={finish_sync[1:0],write_finish_toggle};
            ack_sync<={ack_sync[1:0],commit_ack};scan_start<=0;load_start<=0;
            if(next_press && state==4 && count>1)pending<=1;
            if(auto_press)begin auto_enabled<=~auto_enabled;timer<=0;end
            if(state==4 && auto_enabled && count>1)begin
                if(timer>=CLOCK_HZ*AUTO_SECONDS-1)begin pending<=1;timer<=0;end
                else timer<=timer+1'b1;
            end else timer<=0;
            case(state)
                0:if(sd_ready && reader_ready && !scanned)begin
                    scan_start<=1;scanned<=1;state<=1;status<=1;
                end
                1:if(scan_done && reader_ready)begin
                    if(count==0 || reader_error!=0)begin status<=reader_error!=0?reader_error:4'd10;state<=5;end
                    else begin load_start<=1;load_index<=0;write_buf<=0;source_seen<=0;finish_seen<=0;
                        watchdog<=0;state<=2;status<=2;end
                end
                2:begin
                    watchdog<=watchdog+1'b1;
                    if(source_done)source_seen<=1;
                    if(finished)finish_seen<=1;
                    if(reader_error!=0 || watchdog>=CLOCK_HZ*30-1)begin
                        status<=reader_error!=0?reader_error:4'd11;state<=5;
                    end else if((source_seen||source_done)&&(finish_seen||finished))begin
                        commit_buf<=write_buf;commit_toggle<=~commit_toggle;state<=3;status<=3;
                    end
                end
                3:if(ack_sync[2]==commit_toggle)begin shown<=load_index;state<=4;status<=4;end
                4:if(pending && reader_ready)begin
                    load_index<=next_index;write_buf<=~commit_buf;load_start<=1;pending<=0;
                    source_seen<=0;finish_seen<=0;watchdog<=0;state<=2;status<=2;
                end
                // Reset is required after an error; never publish a partial frame.
                5:begin auto_enabled<=0;pending<=0;end
            endcase
        end
    end
endmodule
