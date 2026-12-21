// Copyright (c) 2026 Jamie Blanks

// Instruction cache data and tag RAMs: 128 lines on one port shared by phase (writes come only
// on CE edges, fetch reads on phi1 edges), and byte access for savestates.

module NECv810_icache_data_ram
(
	input  wire        clk_i,
	input  wire [6:0]  read_addr_i,
	input  wire [6:0]  write_addr_i,
	input  wire        write_en_i,
	input  wire [63:0] write_data_i,
	output wire [63:0] q_o,
	input  wire        savestate_active_i,
	input  wire [9:0]  savestate_addr_i,
	input  wire        savestate_rden_i,
	input  wire        savestate_wren_i,
	input  wire [7:0]  savestate_wdata_i,
	output reg  [7:0]  savestate_rdata_o
);
	wire [63:0] ram_q_w;
	reg [63:0] savestate_merged_data_v;

	assign q_o = ram_q_w;

	// Byte-lane select within the addressed 64-bit cache line.
	always @* begin
		savestate_rdata_o = savestate_rden_i ?
			ram_q_w[{savestate_addr_i[2:0], 3'b000} +: 8] : 8'd0;
		savestate_merged_data_v = ram_q_w;
		savestate_merged_data_v[{savestate_addr_i[2:0], 3'b000} +: 8] =
			savestate_wdata_i;
	end

	cache_ram
	#(
		.ADDR_WIDTH(7),
		.DATA_WIDTH(64)
	)
	u_icache_data
	(
		.clk_i(clk_i),
		.addr_i(savestate_active_i ? savestate_addr_i[9:3] : write_en_i ? write_addr_i : read_addr_i),
		.wren_i(savestate_active_i ? savestate_wren_i : write_en_i),
		.wdata_i(savestate_active_i ? savestate_merged_data_v : write_data_i),
		.q_o(ram_q_w)
	);

endmodule

module NECv810_icache_tag_ram
(
	input  wire        clk_i,
	input  wire [6:0]  read_addr_i,
	input  wire [6:0]  write_addr_i,
	input  wire        write_en_i,
	input  wire [31:0] write_data_i,
	output wire [31:0] q_o,
	input  wire        savestate_active_i,
	input  wire [8:0]  savestate_addr_i,
	input  wire        savestate_rden_i,
	input  wire        savestate_wren_i,
	input  wire [7:0]  savestate_wdata_i,
	output reg  [7:0]  savestate_rdata_o
);
	reg         pw_q = 1'b0;
	reg  [6:0]  pa_q = 7'd0;
	reg  [31:0] pd_q = 32'd0;
	reg         fw_q = 1'b0;
	reg  [31:0] fd_q = 32'd0;
	wire [31:0] ram_q_w;
	wire [31:0] tag_q_w = pw_q ? pd_q : fw_q ? fd_q : ram_q_w;
	reg  [31:0] savestate_merged_data_v;

	assign q_o = tag_q_w;

	always @* begin
		savestate_rdata_o = savestate_rden_i ?
			tag_q_w[{savestate_addr_i[1:0], 3'b000} +: 8] : 8'd0;
		savestate_merged_data_v = tag_q_w;
		savestate_merged_data_v[{savestate_addr_i[1:0], 3'b000} +: 8] =
			savestate_wdata_i;
	end

	wire        we_w = savestate_active_i ? savestate_wren_i : write_en_i;
	wire [6:0]  wa_w = savestate_active_i ? savestate_addr_i[8:2] : write_addr_i;
	wire [31:0] wd_w = savestate_active_i ? savestate_merged_data_v : write_data_i;
	wire [6:0]  ra_w = savestate_active_i ? savestate_addr_i[8:2] : read_addr_i;

	always @(posedge clk_i) begin
		pw_q <= we_w;
		pa_q <= wa_w;
		pd_q <= wd_w;
		fw_q <= pw_q && (pa_q == ra_w);
		fd_q <= pd_q;
	end

	cache_ram_dp
	#(
		.ADDR_WIDTH(7),
		.DATA_WIDTH(32)
	)
	u_icache_tag
	(
		.clk_i(clk_i),
		.addr_a_i(ra_w),
		.wren_a_i(1'b0),
		.wdata_a_i(32'd0),
		.q_a_o(ram_q_w),
		.addr_b_i(pa_q),
		.wren_b_i(pw_q),
		.wdata_b_i(pd_q),
		.q_b_o()
	);

`ifndef SYNTHESIS
	wire [31:0] ref_q_w;
	wire [7:0]  ref_ss_w;
	NECv810_icache_tag_ram_ref u_ref (
		.clk_i(clk_i),
		.read_addr_i(read_addr_i),
		.write_addr_i(write_addr_i),
		.write_en_i(write_en_i),
		.write_data_i(write_data_i),
		.q_o(ref_q_w),
		.savestate_active_i(savestate_active_i),
		.savestate_addr_i(savestate_addr_i),
		.savestate_rden_i(savestate_rden_i),
		.savestate_wren_i(savestate_wren_i),
		.savestate_wdata_i(savestate_wdata_i),
		.savestate_rdata_o(ref_ss_w)
	);
	reg ref_armed_q = 1'b0;
	integer cmp_n = 0;
	always @(posedge clk_i) begin
		ref_armed_q <= 1'b1;
		if (ref_armed_q) begin
			cmp_n = cmp_n + 1;
			if (tag_q_w !== ref_q_w)
				$display("FAIL icache tag RAM %h, original %h", tag_q_w, ref_q_w);
			if (cmp_n == 1000000)
				$display("icache tag RAM compared: %0d clocks", cmp_n);
		end
	end
`endif
endmodule

`ifndef SYNTHESIS
module NECv810_icache_tag_ram_ref
(
	input  wire        clk_i,
	input  wire [6:0]  read_addr_i,
	input  wire [6:0]  write_addr_i,
	input  wire        write_en_i,
	input  wire [31:0] write_data_i,
	output wire [31:0] q_o,
	input  wire        savestate_active_i,
	input  wire [8:0]  savestate_addr_i,
	input  wire        savestate_rden_i,
	input  wire        savestate_wren_i,
	input  wire [7:0]  savestate_wdata_i,
	output reg  [7:0]  savestate_rdata_o
);
	wire [31:0] ram_q_w;
	reg [31:0] savestate_merged_data_v;

	assign q_o = ram_q_w;

	// Byte-lane select within the addressed 32-bit tag word.
	always @* begin
		savestate_rdata_o = savestate_rden_i ?
			ram_q_w[{savestate_addr_i[1:0], 3'b000} +: 8] : 8'd0;
		savestate_merged_data_v = ram_q_w;
		savestate_merged_data_v[{savestate_addr_i[1:0], 3'b000} +: 8] =
			savestate_wdata_i;
	end

	cache_ram
	#(
		.ADDR_WIDTH(7),
		.DATA_WIDTH(32)
	)
	u_icache_tag
	(
		.clk_i(clk_i),
		.addr_i(savestate_active_i ? savestate_addr_i[8:2] : write_en_i ? write_addr_i : read_addr_i),
		.wren_i(savestate_active_i ? savestate_wren_i : write_en_i),
		.wdata_i(savestate_active_i ? savestate_merged_data_v : write_data_i),
		.q_o(ram_q_w)
	);

endmodule
`endif
