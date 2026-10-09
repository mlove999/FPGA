`timescale 1ns/1ps
// Drive rows, read pulled-up columns. KEY0/KEY1 belong to row 0.
module m0_keyboard #(parameter ROW_CYCLES=25000)(
    input clk,input rst,input [3:0] col,
    output reg [3:0] row,output reg next_n,output reg auto_n
);
    reg [3:0] c0,c1;
    reg [1:0] index;
    reg [31:0] timer;
    always @* row=~(4'b0001 << index);
    always @(posedge clk or posedge rst) begin
        if(rst) begin c0<=15;c1<=15;index<=0;timer<=0;next_n<=1;auto_n<=1;end
        else begin
            c0<=col;c1<=c0;
            if(timer==ROW_CYCLES-1) begin
                timer<=0;
                if(index==0) begin next_n<=c1[0];auto_n<=c1[1];end
                index<=index+1'b1;
            end else timer<=timer+1'b1;
        end
    end
endmodule
