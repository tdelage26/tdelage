module akiko_spi
(
	input             clk,
	input             reset,

	input             sck,
	input             ss,
	input             sdi,
	output            sdo,
	output            sdo_sel,

	output reg        enable,
	output reg  [1:0] speed,
	input       [1:0] rst_cnt,

	input             cmd_pending,
	input       [7:0] cmd_byte,
	output      [4:0] cmd_ptr,
	output reg        cmd_done,
	output reg        result_push,
	output reg  [7:0] result_byte,
	output reg        result_done,
	input             sec_req,
	input      [15:0] sec_status,
	output reg        sec_push,
	output reg [15:0] sec_word,
	output reg        sec_done,
	output reg        subcode_push,
	output reg  [7:0] subcode_byte,
	output reg        subcode_done,
	input             rx_busy,
	output reg  [9:0] nvr_addr,
	input       [7:0] nvr_dout,
	output reg        nvr_load_we,
	output reg  [7:0] nvr_load_din,
	output reg        nvr_clear_dirty,
	input             nvr_dirty
);

localparam [2:0] C_STATUS = 3'd0, C_CMD_RD = 3'd1, C_RESULT = 3'd2, C_SECTOR = 3'd3,
                 C_SUBCODE = 3'd4, C_NVR_LOAD = 3'd5, C_NVR_RD = 3'd6, C_CONTROL = 3'd7;

reg [2:0] bit_cnt;
reg [6:0] sdi_sr;
reg       first;
reg       sel_r;
reg [2:0] cmd_r;
reg [4:0] nbyte;
reg [7:0] rx_byte;
reg       rx_tgl  = 1'b0;
reg       cmd_tgl = 1'b0;
reg       end_tgl = 1'b0;
reg [7:0] sdo_sr;

wire [7:0] rx_now = {sdi_sr, sdi};

always @(posedge sck) sdi_sr <= {sdi_sr[5:0], sdi};

always @(posedge sck or posedge ss) begin
	if (ss) begin
		bit_cnt <= 3'd0;
		first   <= 1'b1;
		nbyte   <= 5'd0;
	end else begin
		bit_cnt <= bit_cnt + 3'd1;
		if (bit_cnt == 3'd7) begin
			first <= 1'b0;
			if (!first && nbyte != 5'd31) nbyte <= nbyte + 5'd1;
		end
	end
end

always @(posedge sck) begin
	if (bit_cnt == 3'd7) begin
		if (first) begin
			sel_r <= (rx_now[7:5] == 3'b110);
			cmd_r <= rx_now[4:2];
			if (rx_now[7:5] == 3'b110) cmd_tgl <= ~cmd_tgl;
		end else if (sel_r) begin
			rx_byte <= rx_now;
			rx_tgl  <= ~rx_tgl;
		end
	end
end

always @(posedge ss) end_tgl <= ~end_tgl;

assign sdo_sel = ~ss & ~first & sel_r;
assign cmd_ptr = nbyte;

reg  [7:0] flags_h;
reg [15:0] secst_h;

reg  [7:0] tx_byte;
always @(*) begin
	case (cmd_r)
		C_STATUS: tx_byte = (nbyte == 5'd0) ? flags_h : (nbyte == 5'd1) ? secst_h[15:8] : secst_h[7:0];
		C_CMD_RD: tx_byte = cmd_byte;
		C_NVR_RD: tx_byte = nvr_dout;
		default:  tx_byte = 8'h00;
	endcase
end

always @(negedge sck) begin
	if (bit_cnt == 3'd0) sdo_sr <= tx_byte;
	else                 sdo_sr <= {sdo_sr[6:0], 1'b0};
end
assign sdo = sdo_sel & sdo_sr[7];

reg [2:0] rx_s, cmd_s;
reg [3:0] end_s;
reg [1:0] ss_s;
always @(posedge clk) begin
	rx_s  <= {rx_s[1:0],  rx_tgl};
	cmd_s <= {cmd_s[1:0], cmd_tgl};
	end_s <= {end_s[2:0], end_tgl};
	ss_s  <= {ss_s[0], ss};
end
wire rx_stb  = rx_s[2]  ^ rx_s[1];
wire cmd_stb = cmd_s[2] ^ cmd_s[1];
wire end_stb = end_s[3] ^ end_s[2];

always @(posedge clk) begin
	if (ss_s[1]) begin
		flags_h <= {2'b10, rst_cnt, nvr_dirty, rx_busy, sec_req, cmd_pending};
		secst_h <= sec_status;
	end
end

reg        active;
reg  [2:0] cmd_q;
reg  [1:0] cnt;
reg        any;
reg  [7:0] lo;

always @(posedge clk) begin
	cmd_done        <= 1'b0;
	result_push     <= 1'b0;
	result_done     <= 1'b0;
	sec_push        <= 1'b0;
	sec_done        <= 1'b0;
	subcode_push    <= 1'b0;
	subcode_done    <= 1'b0;
	nvr_load_we     <= 1'b0;
	nvr_clear_dirty <= 1'b0;

	if (nvr_load_we) nvr_addr <= nvr_addr + 10'd1;

	if (reset) begin
		active <= 1'b0;
		enable <= 1'b0;
		speed  <= 2'd0;
	end else begin
		if (cmd_stb) begin
			active <= 1'b1;
			cmd_q  <= cmd_r;
			cnt    <= 2'd0;
			any    <= 1'b0;
		end

		if (rx_stb && active) begin
			any <= 1'b1;
			if (cnt != 2'd3) cnt <= cnt + 2'd1;
			case (cmd_q)
				C_RESULT: begin
					result_push <= 1'b1;
					result_byte <= rx_byte;
				end
				C_SECTOR: begin
					if (!cnt[0]) lo <= rx_byte;
					else begin
						sec_push <= 1'b1;
						sec_word <= {rx_byte, lo};
					end
					cnt <= {1'b0, ~cnt[0]};
				end
				C_SUBCODE: begin
					subcode_push <= 1'b1;
					subcode_byte <= rx_byte;
				end
				C_NVR_LOAD: begin
					if      (cnt == 2'd0) nvr_addr[9:8] <= rx_byte[1:0];
					else if (cnt == 2'd1) nvr_addr[7:0] <= rx_byte;
					else begin
						nvr_load_we  <= 1'b1;
						nvr_load_din <= rx_byte;
					end
				end
				C_NVR_RD: begin
					if      (cnt == 2'd0) nvr_addr[9:8] <= rx_byte[1:0];
					else if (cnt == 2'd1) nvr_addr[7:0] <= rx_byte;
				end
				C_CONTROL: begin
					if (cnt == 2'd0) begin
						enable          <= rx_byte[0];
						speed           <= rx_byte[2:1];
						nvr_clear_dirty <= rx_byte[7];
					end
				end
				default: ;
			endcase
		end

		if (end_stb && active) begin
			active <= 1'b0;
			case (cmd_q)
				C_CMD_RD:  cmd_done     <= any;
				C_RESULT:  result_done  <= 1'b1;
				C_SECTOR:  sec_done     <= 1'b1;
				C_SUBCODE: subcode_done <= 1'b1;
				default: ;
			endcase
		end
	end
end

endmodule
