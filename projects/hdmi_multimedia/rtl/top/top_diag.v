module top_diag(
    input clk,input rst_n,input [3:0] key_col,output [3:0] key_row,
    output [7:0] led,output audio_pwm,
    output HDMI_CLK_P,output HDMI_D0_P,output HDMI_D1_P,output HDMI_D2_P,
    output sd_ncs,output sd_dclk,output sd_mosi,input sd_miso
);
    top #(.DIAGNOSTIC(1)) diagnostic(clk,rst_n,key_col,key_row,led,audio_pwm,
        HDMI_CLK_P,HDMI_D0_P,HDMI_D1_P,HDMI_D2_P,sd_ncs,sd_dclk,sd_mosi,sd_miso);
endmodule
