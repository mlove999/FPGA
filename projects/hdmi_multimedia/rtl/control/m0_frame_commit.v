`timescale 1ns/1ps
// Bundled-data toggle handshake. SD retains the proposed buffer until pixel ACK.
// Commit at the falling edge of VS, ahead of the framebuffer read request.
module m0_frame_commit(
    input clk,input rst,input vs,input request_toggle,input request_buf,
    output reg ack_toggle,output reg buffer,output reg valid
);
    reg [2:0] req;
    reg [1:0] payload;
    reg vs_d;
    always @(posedge clk or posedge rst) begin
        if(rst) begin req<=0;payload<=0;vs_d<=0;ack_toggle<=0;buffer<=0;valid<=0;end
        else begin
            req<={req[1:0],request_toggle};
            payload<={payload[0],request_buf};
            vs_d<=vs;
            if(vs_d && !vs && req[2]!=ack_toggle) begin
                buffer<=payload[1]; valid<=1; ack_toggle<=req[2];
            end
        end
    end
endmodule
