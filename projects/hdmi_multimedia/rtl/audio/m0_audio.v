`timescale 1ns/1ps
// 48k samples/second on average. Sample spacing is 520/521 cycles at 25 MHz.
// Both HDMI PCM and the PWM DAC consume the same 1 kHz, 48-sample sine.
module m0_audio #(parameter CLOCK_HZ=25000000, parameter SAMPLE_HZ=48000)(
    input clk, input rst, input enable,
    output reg valid, output reg [23:0] pcm,
    output pwm, output reg acr_valid
);
    reg [31:0] accumulator;
    reg [5:0] phase;
    reg [7:0] carrier, duty;
    reg [7:0] acr_count;
    wire [32:0] sum = {1'b0,accumulator} + SAMPLE_HZ;
    function signed [15:0] sine;
        input [5:0] p;
        reg [4:0] q;
        reg signed [15:0] a;
        begin
            q = (p < 24) ? p : p-24;
            if(q > 12) q=24-q;
            case(q)
                0:a=0; 1:a=855; 2:a=1696; 3:a=2508;
                4:a=3277; 5:a=3990; 6:a=4634; 7:a=5199;
                8:a=5676; 9:a=6055; 10:a=6330; 11:a=6498;
                default:a=6554;
            endcase
            sine=(p < 24) ? a : -a;
        end
    endfunction
    wire signed [15:0] sample = enable ? sine(phase) : 16'sd0;
    assign pwm = carrier < duty;
    always @(posedge clk or posedge rst) begin
        if(rst) begin
            accumulator<=0; phase<=0; valid<=0; pcm<=0;
            carrier<=0; duty<=128; acr_count<=0; acr_valid<=0;
        end else begin
            carrier<=carrier+1'b1;
            valid<=0; acr_valid<=0;
            if(sum >= CLOCK_HZ) begin
                accumulator<=sum-CLOCK_HZ;
                valid<=1;
                pcm<={sample,8'd0};
                duty<=sample[15:8]+8'd128;
                if(enable) phase<=(phase==47) ? 0 : phase+1'b1;
                else phase<=0;
                if(acr_count==47) begin acr_count<=0; acr_valid<=1; end
                else acr_count<=acr_count+1'b1;
            end else accumulator<=sum[31:0];
        end
    end
endmodule
