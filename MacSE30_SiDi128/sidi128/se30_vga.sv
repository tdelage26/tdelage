module se30_vga (
	input             clk_sys,
	input             pix_ce,
	input             hblank,
	input             vblank,
	input             pix,

	input             clk_vga,
	input             blank_all,
	output reg  [7:0] R,
	output reg  [7:0] G,
	output reg  [7:0] B,
	output reg        HSync,
	output reg        VSync,
	output reg        HBlank,
	output reg        VBlank
);

localparam X0 = 10'd64;
localparam Y0 = 10'd69;

reg fb [0:175103];

reg [8:0] wx = 0;
reg [8:0] wy = 0;
reg       hb_q = 1'b1;
reg       line_act = 1'b0;

always @(posedge clk_sys) begin
	if (pix_ce) begin
		hb_q <= hblank;
		if (vblank) begin
			wy <= 9'd0;
			wx <= 9'd0;
			line_act <= 1'b0;
		end
		else if (!hblank) begin
			if (wy < 9'd342)
				fb[{wy, wx}] <= pix;
			wx <= wx + 9'd1;
			line_act <= 1'b1;
		end
		else if (!hb_q) begin
			wx <= 9'd0;
			if (line_act) wy <= wy + 9'd1;
			line_act <= 1'b0;
		end
	end
end

reg        ce = 1'b0;
reg  [9:0] hc = 0;
reg  [9:0] vc = 0;
reg        q;

wire [9:0] rx = hc - X0;
wire [9:0] ry = vc - Y0;
wire       win = (hc >= X0) && (hc < X0 + 10'd512) && (vc >= Y0) && (vc < Y0 + 10'd342);

always @(posedge clk_vga) begin
	ce <= ~ce;
	q <= fb[{ry[8:0], rx[8:0]}];
	if (ce) begin
		if (hc == 10'd799) begin
			hc <= 10'd0;
			vc <= (vc == 10'd524) ? 10'd0 : vc + 10'd1;
		end
		else
			hc <= hc + 10'd1;

		R <= (win && q && !blank_all) ? 8'hff : 8'h00;
		G <= (win && q && !blank_all) ? 8'hff : 8'h00;
		B <= (win && q && !blank_all) ? 8'hff : 8'h00;
		HBlank <= hc >= 10'd640;
		VBlank <= vc >= 10'd480;
		HSync <= ~(hc >= 10'd656 && hc < 10'd752);
		VSync <= ~(vc >= 10'd490 && vc < 10'd492);
	end
end

endmodule
