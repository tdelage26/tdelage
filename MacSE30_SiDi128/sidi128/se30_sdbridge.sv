module se30_sdbridge #(
	parameter N = 4
) (
	input               clk,
	input               reset,

	input       [N-1:0] c_rd,
	input       [N-1:0] c_wr,
	input    [32*N-1:0] c_lba,
	input     [6*N-1:0] c_blk_cnt,
	input    [16*N-1:0] c_din,
	output reg  [N-1:0] c_ack,
	output reg   [12:0] c_addr,
	output reg   [15:0] c_dout,
	output reg          c_wr_stb,

	output reg   [31:0] m_lba,
	output reg  [N-1:0] m_rd,
	output reg  [N-1:0] m_wr,
	input       [N-1:0] m_ack_x,
	input         [7:0] m_dout,
	input               m_dout_strobe,
	output        [7:0] m_din,
	input         [8:0] m_addr
);

localparam W = (N > 1) ? $clog2(N) : 1;

localparam [1:0] S_IDLE = 2'd0, S_REQ = 2'd1, S_XFER = 2'd2, S_DONE = 2'd3;

reg   [1:0] state = S_IDLE;
reg [W-1:0] cur = 0;
reg         is_wr = 0;
reg  [31:0] lba0 = 0;
reg   [5:0] cnt = 0;
reg   [5:0] blk = 0;
reg   [7:0] lo = 0;
reg         ack_q = 0;

wire        ack = m_ack_x[cur];
wire [15:0] din_cur = c_din[16*cur +: 16];

assign m_din = m_addr[0] ? din_cur[15:8] : din_cur[7:0];

integer i;
reg         found;
reg [W-1:0] sel;
always @(*) begin
	found = 1'b0;
	sel = 0;
	for (i = N - 1; i >= 0; i = i - 1)
		if (!found && (c_rd[i] | c_wr[i])) begin
			found = 1'b1;
			sel = i[W-1:0];
		end
end

always @(posedge clk) begin
	c_wr_stb <= 1'b0;
	ack_q <= ack;

	if (reset) begin
		state <= S_IDLE;
		c_ack <= 0;
		m_rd <= 0;
		m_wr <= 0;
	end
	else case (state)
		S_IDLE:
			if (found) begin
				cur <= sel;
				is_wr <= c_wr[sel];
				lba0 <= c_lba[32*sel +: 32];
				cnt <= c_wr[sel] ? c_blk_cnt[6*sel +: 6] : 6'd0;
				blk <= 6'd0;
				c_ack <= {{(N-1){1'b0}}, 1'b1} << sel;
				state <= S_REQ;
			end

		S_REQ: begin
			m_lba <= lba0 + {26'd0, blk};
			if (is_wr) m_wr[cur] <= 1'b1; else m_rd[cur] <= 1'b1;
			if (ack && !ack_q) begin
				m_rd <= 0;
				m_wr <= 0;
				state <= S_XFER;
			end
		end

		S_XFER: begin
			if (is_wr)
				c_addr <= {blk[4:0], m_addr[8:1]};
			else if (m_dout_strobe) begin
				if (!m_addr[0])
					lo <= m_dout;
				else begin
					c_addr <= {blk[4:0], m_addr[8:1]};
					c_dout <= {m_dout, lo};
					c_wr_stb <= 1'b1;
				end
			end
			if (!ack && ack_q) begin
				if (blk == cnt)
					state <= S_DONE;
				else begin
					blk <= blk + 6'd1;
					state <= S_REQ;
				end
			end
		end

		S_DONE: begin
			c_ack <= 0;
			state <= S_IDLE;
		end
	endcase
end

endmodule
