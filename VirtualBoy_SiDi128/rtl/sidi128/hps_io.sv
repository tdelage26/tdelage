module hps_io
#(
	parameter CONF_STR = "",
	parameter WIDE     = 1,
	parameter VDNUM    = 1
)
(
	input  wire         clk_sys,
	input  wire [150:0] HPS_BUS,
	output wire  [35:0] EXT_BUS,
	output wire  [21:0] gamma_bus,

	output wire   [1:0] buttons,
	output wire [127:0] status,
	input  wire  [15:0] status_menumask,
	input  wire [127:0] status_in,
	input  wire         status_set,
	output wire         forced_scandoubler,
	output wire         direct_video,
	input  wire         video_rotated,
	input  wire         new_vmode,

	output wire  [31:0] joystick_0,
	input  wire  [15:0] joystick_0_rumble,
	input  wire  [15:0] joystick_1_rumble,
	input  wire  [15:0] joystick_2_rumble,
	input  wire  [15:0] joystick_3_rumble,
	input  wire  [15:0] joystick_4_rumble,
	input  wire  [15:0] joystick_5_rumble,
	output wire  [10:0] ps2_key,

	output reg          ioctl_download = 1'b0,
	output reg   [15:0] ioctl_index    = 16'd0,
	output wire         ioctl_wr,
	output reg   [26:0] ioctl_addr     = 27'd0,
	output reg   [15:0] ioctl_dout     = 16'd0,
	input  wire         ioctl_wait,

	output wire   [0:0] img_mounted,
	output wire         img_readonly,
	output wire  [63:0] img_size,
	input  wire  [31:0] sd_lba      [0:0],
	input  wire   [5:0] sd_blk_cnt  [0:0],
	input  wire         sd_rd,
	input  wire         sd_wr,
	output wire         sd_ack,
	output wire  [12:0] sd_buff_addr,
	output wire  [15:0] sd_buff_dout,
	input  wire  [15:0] sd_buff_din [0:0],
	output wire         sd_buff_wr,

	input  wire         info_req,
	input  wire   [7:0] info
);

	assign status             = {64'd0, HPS_BUS[63:0]};
	assign buttons            = HPS_BUS[65:64];
	assign joystick_0         = HPS_BUS[97:66];
	assign ps2_key            = 11'd0;
	assign forced_scandoubler = 1'b0;
	assign direct_video       = 1'b0;
	assign gamma_bus          = 22'd0;

	assign img_mounted  = 1'b0;
	assign img_readonly = 1'b0;
	assign img_size     = 64'd0;
	assign sd_ack       = 1'b0;
	assign sd_buff_addr = 13'd0;
	assign sd_buff_dout = 16'd0;
	assign sd_buff_wr   = 1'b0;

	wire        in_download = HPS_BUS[98];
	wire  [7:0] in_index    = HPS_BUS[106:99];
	wire        in_wr       = HPS_BUS[107];
	wire [26:0] in_addr     = HPS_BUS[134:108];
	wire [15:0] in_data     = HPS_BUS[150:135];

	localparam AW = 5;
	reg [42:0] fifo [0:(1<<AW)-1];
	reg [AW:0] wr_ptr = '0;
	reg [AW:0] rd_ptr = '0;
	wire       empty = (wr_ptr == rd_ptr);
	wire       full  = (wr_ptr[AW-1:0] == rd_ptr[AW-1:0]) && (wr_ptr[AW] != rd_ptr[AW]);

	reg        in_download_q = 1'b0;
	reg        overflow_q    = 1'b0;
	reg        head_valid_q  = 1'b0;

	assign EXT_BUS  = {35'd0, overflow_q};
	assign ioctl_wr = ioctl_download && head_valid_q && !ioctl_wait;

	always @(posedge clk_sys) begin
		in_download_q <= in_download;

		if (in_download && !in_download_q) overflow_q <= 1'b0;
		if (in_wr && in_download) begin
			if (full) begin
				overflow_q <= 1'b1;
			end else begin
				fifo[wr_ptr[AW-1:0]] <= {in_addr, in_data};
				wr_ptr <= wr_ptr + 1'd1;
			end
		end

		if (ioctl_wr) head_valid_q <= 1'b0;

		if (!ioctl_download) begin
			if (in_download && !in_download_q) begin
				ioctl_download <= 1'b1;
				ioctl_index    <= {8'd0, in_index};
			end
		end else if (!head_valid_q) begin
			if (!empty) begin
				{ioctl_addr, ioctl_dout} <= fifo[rd_ptr[AW-1:0]];
				rd_ptr       <= rd_ptr + 1'd1;
				head_valid_q <= 1'b1;
			end else if (!in_download && !in_download_q && !ioctl_wait) begin
				ioctl_download <= 1'b0;
			end
		end
	end

endmodule
