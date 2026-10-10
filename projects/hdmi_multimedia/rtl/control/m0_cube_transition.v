`timescale 1ns/1ps
// Bundled-data commit ownership: no old-buffer reuse until the exact final frame.
module m0_cube_transition(
    input clk,input rst,input vs,input request_toggle,input request_buf,
    input direct_mode,input [1:0] duration,
    output reg ack_toggle,output reg buffer,output reg valid,
    output reg target_buffer,output reg active,output reg [7:0] phase
);
    reg [2:0] req;
    reg [1:0] payload,mode_sync,time0,time1;
    reg vs_d;
    reg [7:0] step;
    always @(posedge clk or posedge rst)begin
        if(rst)begin
            req<=0;payload<=0;mode_sync<=0;time0<=0;time1<=0;vs_d<=0;
            ack_toggle<=0;buffer<=0;target_buffer<=0;valid<=0;active<=0;phase<=0;step<=2;
        end else begin
            req<={req[1:0],request_toggle};payload<={payload[0],request_buf};
            mode_sync<={mode_sync[0],direct_mode};time0<=duration;time1<=time0;vs_d<=vs;
            if(vs_d && !vs)begin
                if(active)begin
                    if(phase+step>=120)begin
                        buffer<=target_buffer;phase<=0;active<=0;ack_toggle<=req[2];
                    end else phase<=phase+step;
                end else if(req[2]!=ack_toggle)begin
                    target_buffer<=payload[1];valid<=1;phase<=0;
                    if(!valid || mode_sync[1] || payload[1]==buffer)begin
                        buffer<=payload[1];ack_toggle<=req[2];
                    end else begin
                        active<=1;
                        case(time1)0:step<=4;2:step<=1;default:step<=2;endcase
                    end
                end
            end
        end
    end
endmodule
