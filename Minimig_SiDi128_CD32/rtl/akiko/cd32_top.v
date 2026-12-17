module cd32_top
(
	input             clk,
	input             clk_114,
	input             clk7_en,
	input             reset,
	input             cpu_reset_n,
	input             cpu_nrst_out,
	input             ntsc,
	output            enabled,

	input             host_req,
	input       [7:1] host_addr,
	input      [15:0] host_din,
	input             host_wr,
	input             host_uds_n,
	input             host_lds_n,
	output reg        host_ack,
	output reg [15:0] host_q,
	output            irq,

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
	output            f_ce,
	output            f_we,
	output     [25:2] f_addr,
	output      [3:0] f_bs,
	output     [31:0] f_wdat,
	input      [15:0] f_rdat,
	input             f_ena,

	input             sck,
	input             ss,
	input             sdi,
	output            sdo,
	output            sdo_sel
);

wire        enable;
wire  [1:0] speed;
assign enabled = enable;

reg  [3:0] rst_stretch = 4'd15;
always @(posedge clk_114) begin
	if (!cpu_reset_n | !cpu_nrst_out) rst_stretch <= 4'd15;
	else if (rst_stretch != 4'd0)     rst_stretch <= rst_stretch - 4'd1;
end
wire       amiga_reset = (rst_stretch != 4'd0);

reg  [1:0] rst_cnt = 2'd0;
reg        rst_d = 1'b0;
always @(posedge clk) begin
	rst_d <= amiga_reset;
	if (rst_d & ~amiga_reset) rst_cnt <= rst_cnt + 2'd1;
end

reg        ak_reset = 1'b1;
always @(posedge clk) ak_reset <= amiga_reset | ~enable;

reg        req_s = 1'b0;
reg  [1:0] hst = 2'd0;
reg        ack_r = 1'b0;
reg        ack_seen = 1'b0;
wire [15:0] ak_dout;
wire       hacc = (hst == 2'd1);
wire       ak_cs = hacc & enable & (host_addr[7:6] == 2'b00);

always @(posedge clk) begin
	req_s <= host_req;
	case (hst)
		2'd0: if (req_s & ~ack_seen) hst <= 2'd1;
		2'd1: begin
			host_q <= ak_dout;
			ack_r  <= 1'b1;
			hst    <= 2'd2;
		end
		default: if (ack_seen) begin
			ack_r <= 1'b0;
			hst   <= 2'd0;
		end
	endcase
	if (reset) begin
		hst   <= 2'd0;
		ack_r <= 1'b0;
	end
end
always @(posedge clk_114) begin
	if (!ack_r)         ack_seen <= 1'b0;
	else if (!host_req) ack_seen <= 1'b1;
	host_ack <= ack_r & host_req & ~ack_seen;
end

wire        dma_req, dma_we, dma_ack, dma_arm;
wire [23:0] dma_baddr;
wire  [7:0] dma_wbyte, dma_rbyte;

wire        b_cmd_pending, b_cmd_done, b_result_push, b_result_done;
wire  [7:0] b_cmd_byte, b_result_byte;
wire  [4:0] b_cmd_ptr;
wire        b_sec_req, b_sec_push, b_sec_done, b_rx_busy;
wire [15:0] b_sec_status, b_sec_word;
wire        b_subcode_push, b_subcode_done;
wire  [7:0] b_subcode_byte;
wire  [9:0] b_nvr_addr;
wire  [7:0] b_nvr_dout, b_nvr_load_din;
wire        b_nvr_load_we, b_nvr_clear_dirty, b_nvr_dirty;

akiko_cd akiko_cd
(
	.clk                 (clk),
	.reset               (ak_reset),
	.cd_speed            (speed),
	.ntsc                (ntsc),
	.cs                  (ak_cs),
	.rd                  (~host_wr),
	.wr                  (host_wr),
	.lds                 (~host_lds_n),
	.uds                 (~host_uds_n),
	.addr                (host_addr[5:1]),
	.din                 (host_din),
	.dout                (ak_dout),
	.akiko_irq           (irq),

	.dma_req             (dma_req),
	.dma_we              (dma_we),
	.dma_baddr           (dma_baddr),
	.dma_wbyte           (dma_wbyte),
	.dma_rbyte           (dma_rbyte),
	.dma_ack             (dma_ack),
	.dma_arm             (dma_arm),

	.hps_cmd_pending     (b_cmd_pending),
	.hps_cmd_byte        (b_cmd_byte),
	.hps_cmd_ptr         (b_cmd_ptr),
	.hps_cmd_done        (b_cmd_done),
	.hps_result_push     (b_result_push),
	.hps_result_byte     (b_result_byte),
	.hps_result_done     (b_result_done),

	.hps_sec_req         (b_sec_req),
	.hps_sec_status      (b_sec_status),
	.hps_sec_push        (b_sec_push),
	.hps_sec_word        (b_sec_word),
	.hps_sec_done        (b_sec_done),

	.hps_rx_busy         (b_rx_busy),

	.hps_nvr_addr        (b_nvr_addr),
	.hps_nvr_dout        (b_nvr_dout),
	.hps_nvr_clear_dirty (b_nvr_clear_dirty),
	.hps_nvr_dirty       (b_nvr_dirty),

	.nvr_load_addr       (b_nvr_addr),
	.nvr_load_din        (b_nvr_load_din),
	.nvr_load_we         (b_nvr_load_we),

	.hps_subcode_push    (b_subcode_push),
	.hps_subcode_byte    (b_subcode_byte),
	.hps_subcode_done    (b_subcode_done)
);

akiko_spi akiko_spi
(
	.clk             (clk),
	.reset           (reset),
	.sck             (sck),
	.ss              (ss),
	.sdi             (sdi),
	.sdo             (sdo),
	.sdo_sel         (sdo_sel),
	.enable          (enable),
	.speed           (speed),
	.rst_cnt         (rst_cnt),
	.cmd_pending     (b_cmd_pending),
	.cmd_byte        (b_cmd_byte),
	.cmd_ptr         (b_cmd_ptr),
	.cmd_done        (b_cmd_done),
	.result_push     (b_result_push),
	.result_byte     (b_result_byte),
	.result_done     (b_result_done),
	.sec_req         (b_sec_req),
	.sec_status      (b_sec_status),
	.sec_push        (b_sec_push),
	.sec_word        (b_sec_word),
	.sec_done        (b_sec_done),
	.subcode_push    (b_subcode_push),
	.subcode_byte    (b_subcode_byte),
	.subcode_done    (b_subcode_done),
	.rx_busy         (b_rx_busy),
	.nvr_addr        (b_nvr_addr),
	.nvr_dout        (b_nvr_dout),
	.nvr_load_we     (b_nvr_load_we),
	.nvr_load_din    (b_nvr_load_din),
	.nvr_clear_dirty (b_nvr_clear_dirty),
	.nvr_dirty       (b_nvr_dirty)
);

akiko_chipdma akiko_chipdma
(
	.clk       (clk),
	.clk_114   (clk_114),
	.clk7_en   (clk7_en),
	.reset     (ak_reset),
	.m_addr    (m_addr),
	.m_bhe_n   (m_bhe_n),
	.m_ble_n   (m_ble_n),
	.m_bhe2_n  (m_bhe2_n),
	.m_ble2_n  (m_ble2_n),
	.m_we_n    (m_we_n),
	.m_oe_n    (m_oe_n),
	.m_data    (m_data),
	.s_addr    (s_addr),
	.s_bhe_n   (s_bhe_n),
	.s_ble_n   (s_ble_n),
	.s_bhe2_n  (s_bhe2_n),
	.s_ble2_n  (s_ble2_n),
	.s_we_n    (s_we_n),
	.s_oe_n    (s_oe_n),
	.wb_pending(wb_pending),
	.fast_ok   (fast_ok),
	.f_ce      (f_ce),
	.f_we      (f_we),
	.f_addr    (f_addr),
	.f_bs      (f_bs),
	.f_wdat    (f_wdat),
	.f_rdat    (f_rdat),
	.f_ena     (f_ena),
	.s_data    (s_data),
	.s_rdata   (s_rdata),
	.dma_req   (dma_req),
	.dma_we    (dma_we),
	.dma_baddr (dma_baddr),
	.dma_wbyte (dma_wbyte),
	.dma_rbyte (dma_rbyte),
	.dma_ack   (dma_ack),
	.dma_arm   (dma_arm)
);

endmodule
