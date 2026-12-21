module video_freak
(
	input  wire        CLK_VIDEO,
	input  wire        CE_PIXEL,
	input  wire        VGA_VS,
	input  wire [11:0] HDMI_WIDTH,
	input  wire [11:0] HDMI_HEIGHT,
	output wire        VGA_DE,
	output wire [12:0] VIDEO_ARX,
	output wire [12:0] VIDEO_ARY,

	input  wire        VGA_DE_IN,
	input  wire [11:0] ARX,
	input  wire [11:0] ARY,
	input  wire [11:0] CROP_SIZE,
	input  wire  [4:0] CROP_OFF,
	input  wire  [2:0] SCALE
);
	assign VGA_DE    = VGA_DE_IN;
	assign VIDEO_ARX = {1'b0, ARX};
	assign VIDEO_ARY = {1'b0, ARY};
endmodule
