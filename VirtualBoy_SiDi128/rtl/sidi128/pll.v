module pll
(
	input  wire refclk,
	input  wire rst,
	output wire outclk_0,
	output wire outclk_1,
	output wire outclk_2,
	output wire locked
);
	pll_virtualboy_sidi128 pll_inst (
		.inclk0 ( refclk   ),
		.c0     ( outclk_0 ),
		.c1     ( outclk_1 ),
		.c2     ( outclk_2 ),
		.locked ( locked   )
	);
endmodule
