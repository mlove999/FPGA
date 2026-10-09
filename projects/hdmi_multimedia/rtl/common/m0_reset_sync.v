`timescale 1ns/1ps
module m0_reset_sync(input clk, input arst, output rst);
    reg [2:0] sync;
    always @(posedge clk or posedge arst)
        if (arst) sync <= 3'b111;
        else sync <= {sync[1:0], 1'b0};
    assign rst = sync[2];
endmodule
