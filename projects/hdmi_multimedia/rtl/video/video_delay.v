module video_delay
#(
	parameter DATA_WIDTH = 24                       // Video data one clock data width
)
(
	input                       video_clk,          // Video pixel clock
	input                       rst,
	output                      read_en,            // Read data enable
	input[DATA_WIDTH - 1:0]     read_data,          // Read data
	input                      hs,                 // horizontal synchronization
	input                      vs,                 // vertical synchronization
	input                      de,                 // video valid

	output                      hs_r,                 // horizontal synchronization
	output                      vs_r,                 // vertical synchronization
	output                      de_r,                 // video valid
	output[DATA_WIDTH - 1:0]    vout_data           // video data

);
reg [20:0] hs_d;
reg [20:0] vs_d;
reg [20:0] de_d;
reg[DATA_WIDTH - 1:0]  vout_data_r;

assign read_en = de_d[18];
assign hs_r = hs_d[20];
assign vs_r = vs_d[20];
assign de_r = de_d[20];
assign vout_data = vout_data_r;
always@(posedge video_clk or posedge rst)
begin
	if(rst == 1'b1)
		vout_data_r <= {DATA_WIDTH{1'b0}};
	else if(de_d[19])
		vout_data_r <= read_data;
	else
		vout_data_r <= {DATA_WIDTH{1'b0}};
end
always @(posedge video_clk or posedge rst)begin
	if(rst)begin
    	hs_d <= 20'b0;
        vs_d <= 20'b0;
        de_d <= 20'b0;
    end
	else begin
    	
    	hs_d <= {hs_d[19:0],hs};
        vs_d <= {vs_d[19:0],vs};
        de_d <= {de_d[19:0],de};
    end
end
endmodule

// Never repeat a stale B texel when FIFO data is missing on the next line.
// Any damaged frame is blanked to its end, then VS and the read handshake reset it.
module m0_photo_output(
    input video_clk,input rst,output read_en,input [23:0] read_data,
    input read_data_valid,input hs,input vs,input de,
    output hs_r,output vs_r,output de_r,output reg [23:0] vout_data
);
    reg [20:0] hs_d,vs_d,de_d;
    reg poisoned,vs_prev;
    assign read_en=de_d[18];
    assign hs_r=hs_d[20];assign vs_r=vs_d[20];assign de_r=de_d[20];
    always @(posedge video_clk or posedge rst)begin
        if(rst)begin
            hs_d<=0;vs_d<=0;de_d<=0;vout_data<=0;poisoned<=0;vs_prev<=0;
        end else begin
            hs_d<={hs_d[19:0],hs};vs_d<={vs_d[19:0],vs};de_d<={de_d[19:0],de};vs_prev<=vs;
            if(vs_prev && !vs)poisoned<=0;
            else if(de_d[19] && !read_data_valid)poisoned<=1;
            if(de_d[19] && read_data_valid && !poisoned)vout_data<=read_data;
            else vout_data<=0;
        end
    end
endmodule
