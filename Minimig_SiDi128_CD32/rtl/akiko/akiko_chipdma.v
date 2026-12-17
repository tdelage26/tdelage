module akiko_chipdma
(
	input             clk,
	input             clk_114,
	input             clk7_en,
	input             reset,

	input      [22:1] m_addr,
	input             m_bhe_n,
	input             m_ble_n,
	input             m_bhe2_n,
	input             m_ble2_n,
	input             m_we_n,
	input             m_oe_n,
	input      [15:0] m_data,

	output     [22:1] s_addr,
	output            s_bhe_n,
	output            s_ble_n,
	output            s_bhe2_n,
	output            s_ble2_n,
	output            s_we_n,
	output            s_oe_n,
	output     [15:0] s_data,
	input      [15:0] s_rdata,
	input             wb_pending,
	input             fast_ok,
	output reg        f_ce = 1'b0,
	output            f_we,
	output     [25:2] f_addr,
	output      [3:0] f_bs,
	output     [31:0] f_wdat,
	input      [15:0] f_rdat,
	input             f_ena,

	input             dma_req,
	input             dma_we,
	input      [23:0] dma_baddr,
	input       [7:0] dma_wbyte,
	output reg  [7:0] dma_rbyte,
	output reg        dma_ack,
	output            dma_arm
);

reg        win = 1'b0;
reg        winv = 1'b0;
reg [23:0] a_addr;
reg        a_we;
reg        a_valid;
reg        a_fast;
reg  [7:0] a_wbyte;

wire idle = m_oe_n & m_we_n;

reg        en_d;
reg  [3:0] c;
(* preserve *) reg sampled = 1'b0;
(* preserve *) reg taken = 1'b0;
reg        tk_hold = 1'b0;
reg        wbp = 1'b0;
(* preserve *) reg wb_block = 1'b0;
always @(posedge clk_114) begin
	en_d <= clk7_en;
	c    <= (en_d & ~clk7_en) ? 4'd1 : c + 4'd1;
	wbp  <= wb_pending;
	if (c == 4'd14)
		wb_block <= wbp | wb_pending;
	if (c == 4'd1) begin
		sampled <= 1'b1;
		taken   <= winv & idle & ~wb_block;
		tk_hold <= winv & idle & ~wb_block;
	end else if (c == 4'd12) begin
		sampled <= 1'b0;
		taken   <= 1'b0;
	end
end

wire drv = taken | (winv & ~sampled & idle & ~wb_block);

assign s_addr   = drv ? {2'b00, a_addr[20:1]} : m_addr;

assign f_addr = {2'b00, a_addr[23] ^ (a_addr[22] | a_addr[21]), a_addr[22:2]};
assign f_bs   = 4'b0001 << a_addr[1:0];
assign f_wdat = {4{a_wbyte}};
assign f_we   = a_we;
reg        f_req_t = 1'b0;
reg        f_seen  = 1'b0;
reg        f_done_t = 1'b0;
reg        f_ack_t = 1'b0;
reg  [1:0] f_st = 2'd0;
reg [15:0] f_w0, f_w1;
always @(posedge clk_114) begin
	if (reset) begin
		f_ce <= 1'b0;
		f_st <= 2'd0;
		f_seen <= f_req_t;
	end else case (f_st)
		2'd0: if (f_req_t != f_seen) begin
			f_seen <= f_req_t;
			f_ce   <= 1'b1;
			f_st   <= 2'd1;
		end
		2'd1: if (f_ena) begin
			f_ce <= 1'b0;
			f_w0 <= f_rdat;
			if (a_we) begin
				f_done_t <= ~f_done_t;
				f_st     <= 2'd0;
			end else
				f_st <= 2'd2;
		end
		2'd2: if (f_ena) begin
			f_w1     <= f_rdat;
			f_done_t <= ~f_done_t;
			f_st     <= 2'd0;
		end
		default: f_st <= 2'd0;
	endcase
end
wire [15:0] f_word = a_addr[1] ? f_w1 : f_w0;
wire  [7:0] f_byte = a_addr[0] ? f_word[7:0] : f_word[15:8];

assign s_bhe_n  = drv ?  a_addr[0]            : m_bhe_n;
assign s_ble_n  = drv ? ~a_addr[0]            : m_ble_n;
assign s_bhe2_n = drv ? 1'b1                  : m_bhe2_n;
assign s_ble2_n = drv ? 1'b1                  : m_ble2_n;
assign s_we_n   = drv ? ~a_we                 : m_we_n;
assign s_oe_n   = drv ?  a_we                 : m_oe_n;
assign s_data   = drv ? {a_wbyte, a_wbyte}    : m_data;

wire start = clk7_en & ~win & ~dma_ack & dma_req;
assign dma_arm = start;

always @(posedge clk) begin
	dma_ack <= 1'b0;
	if (reset) begin
		win  <= 1'b0;
		winv <= 1'b0;
	end else if (clk7_en) begin
		if (win) begin
			if (a_fast ? (f_done_t != f_ack_t) : (tk_hold | ~a_valid)) begin
				win       <= 1'b0;
				winv      <= 1'b0;
				f_ack_t   <= f_done_t;
				dma_ack   <= 1'b1;
				dma_rbyte <= ~a_valid ? 8'h00 : a_fast ? f_byte : a_addr[0] ? s_rdata[7:0] : s_rdata[15:8];
			end
		end else if (start) begin
			win     <= 1'b1;
			winv    <= (dma_baddr[23:21] == 3'd0);
			a_addr  <= dma_baddr;
			a_fast  <= fast_ok && dma_baddr[23:21] != 3'd0 && dma_baddr[23:21] <= 3'd4;
			a_valid <= (dma_baddr[23:21] == 3'd0) || (fast_ok && dma_baddr[23:21] <= 3'd4);
			a_we    <= dma_we;
			a_wbyte <= dma_wbyte;
			if (fast_ok && dma_baddr[23:21] != 3'd0 && dma_baddr[23:21] <= 3'd4)
				f_req_t <= ~f_req_t;
		end
	end
end

endmodule
