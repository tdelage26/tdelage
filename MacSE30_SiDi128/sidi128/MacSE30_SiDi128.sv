module MacSE30_SiDi128(
	input         CLOCK_27,
`ifdef USE_CLOCK_50
	input         CLOCK_50,
`endif

	output        LED,
	output [VGA_BITS-1:0] VGA_R,
	output [VGA_BITS-1:0] VGA_G,
	output [VGA_BITS-1:0] VGA_B,
	output        VGA_HS,
	output        VGA_VS,

`ifdef USE_HDMI
	output        HDMI_RST,
	output  [7:0] HDMI_R,
	output  [7:0] HDMI_G,
	output  [7:0] HDMI_B,
	output        HDMI_HS,
	output        HDMI_VS,
	output        HDMI_PCLK,
	output        HDMI_DE,
	inout         HDMI_SDA,
	inout         HDMI_SCL,
	input         HDMI_INT,
`endif

	input         SPI_SCK,
	inout         SPI_DO,
	input         SPI_DI,
	input         SPI_SS2,
	input         SPI_SS3,
	input         CONF_DATA0,

`ifdef USE_QSPI
	input         QSCK,
	input         QCSn,
	inout   [3:0] QDAT,
`endif
`ifndef NO_DIRECT_UPLOAD
	input         SPI_SS4,
`endif

	output [12:0] SDRAM_A,
	inout  [15:0] SDRAM_DQ,
	output        SDRAM_DQML,
	output        SDRAM_DQMH,
	output        SDRAM_nWE,
	output        SDRAM_nCAS,
	output        SDRAM_nRAS,
	output        SDRAM_nCS,
	output  [1:0] SDRAM_BA,
	output        SDRAM_CLK,
	output        SDRAM_CKE,

`ifdef DUAL_SDRAM
	output [12:0] SDRAM2_A,
	inout  [15:0] SDRAM2_DQ,
	output        SDRAM2_DQML,
	output        SDRAM2_DQMH,
	output        SDRAM2_nWE,
	output        SDRAM2_nCAS,
	output        SDRAM2_nRAS,
	output        SDRAM2_nCS,
	output  [1:0] SDRAM2_BA,
	output        SDRAM2_CLK,
	output        SDRAM2_CKE,
`endif

	output        AUDIO_L,
	output        AUDIO_R,
`ifdef I2S_AUDIO
	output        I2S_BCK,
	output        I2S_LRCK,
	output        I2S_DATA,
`endif
`ifdef I2S_AUDIO_HDMI
	output        HDMI_MCLK,
	output        HDMI_BCK,
	output        HDMI_LRCK,
	output        HDMI_SDATA,
`endif
`ifdef SPDIF_AUDIO
	output        SPDIF,
`endif
`ifdef USE_AUDIO_IN
	input         AUDIO_IN,
`endif
`ifdef SIDI128_EXPANSION
	input         UART_CTS,
	output        UART_RTS,
	inout         EXP7,
	inout         MOTOR_CTRL,
`endif
	input         UART_RX,
	output        UART_TX
);

`ifdef NO_DIRECT_UPLOAD
wire SPI_SS4 = 1;
`endif

`ifdef USE_QSPI
assign QDAT = 4'hZ;
`endif

`ifdef VGA_8BIT
localparam VGA_BITS = 8;
`else
localparam VGA_BITS = 6;
`endif

`ifdef USE_HDMI
localparam bit HDMI = 1;
assign HDMI_RST = 1'b1;
`else
localparam bit HDMI = 0;
`endif

`ifdef BIG_OSD
localparam bit BIG_OSD = 1;
`define SEP "-;",
`else
localparam bit BIG_OSD = 0;
`define SEP
`endif

`ifdef DUAL_SDRAM
assign SDRAM2_A    = 13'hZZZZ;
assign SDRAM2_BA   = 0;
assign SDRAM2_DQML = 1;
assign SDRAM2_DQMH = 1;
assign SDRAM2_CKE  = 0;
assign SDRAM2_CLK  = 0;
assign SDRAM2_nCS  = 1;
assign SDRAM2_DQ   = 16'hZZZZ;
assign SDRAM2_nCAS = 1;
assign SDRAM2_nRAS = 1;
assign SDRAM2_nWE  = 1;
`endif

`ifdef SIDI128_EXPANSION
assign EXP7       = 1'bZ;
assign MOTOR_CTRL = 1'bZ;
assign UART_RTS   = 1'b1;
`endif
assign UART_TX = 1'b1;

`include "build_id.v"

localparam EXT_DRIVE = 0;
localparam CDROM_EN  = 1;
`ifdef MACIICX
localparam IICX      = 1;
`else
localparam IICX      = 0;
`endif

localparam CONF_STR = {
`ifdef MACIICX
	"MACIICX;;",
`else
	"MACSE30;;",
`endif
	"S0U,DSKIMG,Mount Floppy;",
	"S1U,IMGVHD,Mount SCSI-0;",
	"S2U,IMGVHD,Mount SCSI-1;",
	"S3U,ISOTOA,Mount CD-ROM;",
	`SEP
	"OAB,Memory,8 MB,16 MB,32 MB;",
	"O67,Mouse speed,Normal,/2,/4,/8;",
	"OCD,CPU caches,On,Data off,Both off;",
`ifdef MACIICX
	"O5,Power switch,Normal,Locked on;",
`endif
	`SEP
	"T0,Reset & Apply Memory;",
	"V,v",`BUILD_DATE
};

wire clk_sys, clk_mem, clk_sdc, clk_capa, clk_capb, pll_locked;
wire clk_vga2, clk_vga;
`ifdef MACIICX
wire clk_pix = clk_vga2;
`else
wire clk_pix = clk_sys;
`endif

pll_main pll
(
	.inclk0(CLOCK_27),
	.c0(clk_sys),
	.c1(clk_mem),
	.c2(clk_sdc),
	.c3(clk_capa),
	.c4(clk_capb),
	.locked(pll_locked)
);

pll_vga pll_vga
(
	.inclk0(CLOCK_27),
	.c0(clk_vga2),
	.c1(clk_vga),
	.locked()
);

wire  [63:0] status;
wire   [1:0] buttons;
wire   [1:0] switches;
wire         scandoubler_disable;
wire         ypbpr;
wire         no_csync;
wire  [63:0] rtc;

wire         key_pressed, key_extended, key_strobe;
wire   [7:0] key_code;
wire   [8:0] mouse_x, mouse_y;
wire   [7:0] mouse_flags;
wire         mouse_strobe;

wire  [31:0] m_lba;
wire   [3:0] m_rd, m_wr;
wire         m_ack_any;
wire   [3:0] m_ack_x;
wire   [7:0] m_dout;
wire         m_dout_strobe;
wire   [7:0] m_din;
wire   [8:0] m_addr;
wire   [3:0] m_mounted;
wire  [63:0] img_size;

wire         i2c_start, i2c_read, i2c_end, i2c_ack;
wire   [6:0] i2c_addr;
wire   [7:0] i2c_subaddr, i2c_dout, i2c_din;

localparam [31:0] USER_IO_FEAT = 32'h0 | (BIG_OSD ? 32'h2000 : 32'h0) | (HDMI ? 32'h4000 : 32'h0);

user_io #(
	.STRLEN     ($size(CONF_STR)>>3),
	.SD_IMAGES  (4),
	.FEATURES   (USER_IO_FEAT),
	.PS2DIV     (1000)
) user_io (
	.clk_sys        (clk_sys),
	.clk_sd         (clk_sys),
	.conf_str       (CONF_STR),
	.conf_chr       (8'd0),
	.conf_addr      (),
	.SPI_CLK        (SPI_SCK),
	.SPI_SS_IO      (CONF_DATA0),
	.SPI_MISO       (SPI_DO),
	.SPI_MOSI       (SPI_DI),

	.status         (status),
	.buttons        (buttons),
	.switches       (switches),
	.scandoubler_disable (scandoubler_disable),
	.ypbpr          (ypbpr),
	.no_csync       (no_csync),
	.core_mod       (),
	.rtc            (rtc),

	.joystick_0     (),
	.joystick_1     (),
	.joystick_2     (),
	.joystick_3     (),
	.joystick_4     (),
	.joystick_analog_0 (),
	.joystick_analog_1 (),

	.sd_lba         (m_lba),
	.sd_rd          (m_rd),
	.sd_wr          (m_wr),
	.sd_ack         (m_ack_any),
	.sd_ack_conf    (),
	.sd_ack_x       (m_ack_x),
	.sd_conf        (1'b0),
	.sd_sdhc        (1'b1),
	.sd_dout        (m_dout),
	.sd_dout_strobe (m_dout_strobe),
	.sd_din         (m_din),
	.sd_din_strobe  (),
	.sd_buff_addr   (m_addr),
	.img_mounted    (m_mounted),
	.img_size       (img_size),

	.ps2_kbd_clk    (),
	.ps2_kbd_data   (),
	.ps2_kbd_clk_i  (1'b1),
	.ps2_kbd_data_i (1'b1),
	.ps2_mouse_clk  (),
	.ps2_mouse_data (),
	.ps2_mouse_clk_i(1'b1),
	.ps2_mouse_data_i(1'b1),

	.key_pressed    (key_pressed),
	.key_extended   (key_extended),
	.key_code       (key_code),
	.key_strobe     (key_strobe),
	.kbd_out_data   (8'd0),
	.kbd_out_strobe (1'b0),
	.leds           (8'd0),

	.mouse_x        (mouse_x),
	.mouse_y        (mouse_y),
	.mouse_z        (),
	.mouse_flags    (mouse_flags),
	.mouse_strobe   (mouse_strobe),
	.mouse_idx      (),

	.i2c_start      (i2c_start),
	.i2c_read       (i2c_read),
	.i2c_addr       (i2c_addr),
	.i2c_subaddr    (i2c_subaddr),
	.i2c_dout       (i2c_dout),
	.i2c_din        (i2c_din),
	.i2c_ack        (i2c_ack),
	.i2c_end        (i2c_end),

	.serial_data    (8'd0),
	.serial_strobe  (1'b0)
);

reg [10:0] ps2_key   = 11'd0;
reg [24:0] ps2_mouse = 25'd0;
always @(posedge clk_sys) begin
	if (key_strobe)   ps2_key   <= {~ps2_key[10], key_pressed, key_extended, key_code};
	if (mouse_strobe) ps2_mouse <= {~ps2_mouse[24], mouse_y[7:0], mouse_x[7:0], mouse_flags};
end
wire [24:0] ps2_mouse_s;

wire [32:0] TIMESTAMP;
rtc_to_unix rtc_to_unix
(
	.clk       (clk_sys),
	.rtc       (rtc),
	.timestamp (TIMESTAMP)
);

wire        ioctl_download;
wire  [7:0] ioctl_index;
wire        ioctl_wr;
wire [26:0] ioctl_addr;
wire [15:0] ioctl_dout;
wire        ioctl_wait;

data_io #(.DOUT_16(1'b1)) data_io
(
	.clk_sys        (clk_sys),
	.SPI_SCK        (SPI_SCK),
	.SPI_SS2        (SPI_SS2),
	.SPI_SS4        (SPI_SS4),
	.SPI_DI         (SPI_DI),
	.SPI_DO         (SPI_DO),
	.QCSn           (1'b1),
	.QSCK           (1'b1),
	.QDAT           (4'hF),
	.clkref_n       (ioctl_wait),
	.ioctl_download (ioctl_download),
	.ioctl_upload   (),
	.ioctl_index    (ioctl_index),
	.ioctl_wr       (ioctl_wr),
	.ioctl_addr     (ioctl_addr),
	.ioctl_dout     (ioctl_dout),
	.ioctl_din      (16'd0),
	.ioctl_fileext  (),
	.ioctl_filesize (),
	.hdd_clk        (1'b0),
	.hdd_cmd_req    (1'b0),
	.hdd_cdda_req   (1'b0),
	.hdd_dat_req    (1'b0),
	.hdd_cdda_wr    (),
	.hdd_status_wr  (),
	.hdd_addr       (),
	.hdd_wr         (),
	.hdd_data_out   (),
	.hdd_data_in    (16'd0),
	.hdd_data_rd    (),
	.hdd_data_wr    (),
	.hdd0_ena       (),
	.hdd1_ena       ()
);

wire   [5:0] img_mounted = {1'b0, m_mounted[3:1], 1'b0, m_mounted[0]};
wire         img_readonly = 1'b0;
wire  [31:0] sd_lba[6];
wire   [5:0] sd_blk_cnt[6];
wire  [15:0] sd_buff_din[6];
wire   [5:0] sd_rd, sd_wr, sd_ack;
wire         sd_buff_wr;
wire  [12:0] sd_buff_addr;
wire  [15:0] sd_buff_dout;
wire  [31:0] flp_sd_lba, flp2_sd_lba, flp_wr_lba, flp2_wr_lba;
wire         flp_sd_wr, flp2_sd_wr;
wire  [15:0] flp_sd_din, flp2_sd_din;
wire  [95:0] scsi_io_lba;
wire  [47:0] scsi_sd_buff_din;
wire   [2:0] scsi_io_rd, scsi_io_wr;
wire  [17:0] scsi_io_blk_cnt;
assign sd_lba[0]      = flp_sd_wr  ? flp_wr_lba  : flp_sd_lba;
assign sd_lba[1]      = flp2_sd_wr ? flp2_wr_lba : flp2_sd_lba;
assign sd_lba[2]      = scsi_io_lba[31:0];
assign sd_lba[3]      = scsi_io_lba[63:32];
assign sd_lba[4]      = scsi_io_lba[95:64];
assign sd_lba[5]      = 32'd0;
assign sd_blk_cnt[0]  = 6'd0;
assign sd_blk_cnt[1]  = 6'd0;
assign sd_blk_cnt[2]  = scsi_io_blk_cnt[5:0];
assign sd_blk_cnt[3]  = scsi_io_blk_cnt[11:6];
assign sd_blk_cnt[4]  = 6'd0;
assign sd_blk_cnt[5]  = 6'd0;
assign sd_buff_din[0] = flp_sd_din;
assign sd_buff_din[1] = flp2_sd_din;
assign sd_buff_din[2] = scsi_sd_buff_din[15:0];
assign sd_buff_din[3] = scsi_sd_buff_din[31:16];
assign sd_buff_din[4] = scsi_sd_buff_din[47:32];
assign sd_buff_din[5] = 16'd0;
assign sd_rd[4:2]     = scsi_io_rd;
assign sd_rd[5]       = 1'b0;
assign sd_wr          = {1'b0, 1'b0, scsi_io_wr[1:0], flp2_sd_wr, flp_sd_wr};

wire [3:0] b_ack;
assign sd_ack = {1'b0, b_ack[3:1], 1'b0, b_ack[0]};

se30_sdbridge #(.N(4)) sdbridge
(
	.clk(clk_sys), .reset(!pll_locked),
	.c_rd({sd_rd[4], sd_rd[3], sd_rd[2], sd_rd[0]}),
	.c_wr({sd_wr[4], sd_wr[3], sd_wr[2], sd_wr[0]}),
	.c_lba({sd_lba[4], sd_lba[3], sd_lba[2], sd_lba[0]}),
	.c_blk_cnt({sd_blk_cnt[4], sd_blk_cnt[3], sd_blk_cnt[2], sd_blk_cnt[0]}),
	.c_din({sd_buff_din[4], sd_buff_din[3], sd_buff_din[2], sd_buff_din[0]}),
	.c_ack(b_ack),
	.c_addr(sd_buff_addr),
	.c_dout(sd_buff_dout),
	.c_wr_stb(sd_buff_wr),
	.m_lba(m_lba),
	.m_rd(m_rd),
	.m_wr(m_wr),
	.m_ack_x(m_ack_x),
	.m_dout(m_dout),
	.m_dout_strobe(m_dout_strobe),
	.m_din(m_din),
	.m_addr(m_addr)
);

wire sdram_ready;

reg phi = 0;
always @(posedge clk_sys) phi <= ~phi;
wire phi1 = ~phi;
wire phi2 = phi;

reg [1:0] lock_s = 0;
always @(posedge clk_sys) lock_s <= {lock_s[0], pll_locked};

reg         machine_reset_n = 0;
wire        poweroff_req;
`ifdef MACIICX
wire        pwr_off, pwr_restart;
reg         pwr_key_q = 0;
always @(posedge clk_sys) pwr_key_q <= ps2_key[10];
iicx_power iicx_power
(
	.clk(clk_sys), .running(machine_reset_n), .poweroff_req(poweroff_req), .locked(status[5]),
	.power_key(ps2_key[10] != pwr_key_q && ps2_key[9] && ps2_key[8] && ps2_key[7:0] == 8'h37),
	.reset_req(status[0] || buttons[1]),
	.off(pwr_off), .restart(pwr_restart)
);
`else
wire        pwr_off = 1'b0, pwr_restart = 1'b0;
`endif

reg rom_loaded = 0;
always @(posedge clk_sys) if (ioctl_download && ioctl_index[5:0] == 6'h00) rom_loaded <= 1'b1;

reg [15:0] rst_cnt = '1;
always @(posedge clk_sys) begin
	if (!lock_s[1] || !rom_loaded || !sdram_ready || status[0] || buttons[1] || ioctl_download || pwr_off || pwr_restart) begin
		rst_cnt <= '1;
		machine_reset_n <= 0;
	end else if (rst_cnt != 0) rst_cnt <= rst_cnt - 1'd1;
	else machine_reset_n <= 1;
end

wire        c1_ok;
wire  [1:0] mem_max = 2'd2;
reg   [1:0] ram_size = 0;
always @(posedge clk_sys) if (!machine_reset_n) ram_size <= (status[11:10] > mem_max) ? mem_max : status[11:10];

wire        pram_h_we = 1'b0;
wire  [7:0] pram_h_addr = 8'd0, pram_h_wdata = 8'd0, pram_h_raddr = 8'd0;
wire  [7:0] pram_h_rdata;
wire        pram_wr;

wire boot0 = (ioctl_index[5:0] == 6'h00) && (ioctl_addr[26:18] == 9'd0);
`ifdef MACIICX
wire [26:0] b3_off = ioctl_addr - 27'h40400;
wire boot1 = 1'b0;
wire boot2 = (ioctl_index[5:0] == 6'h00) && (ioctl_addr[26:10] == 17'h00100);
wire boot3 = (ioctl_index[5:0] == 6'h00) && (ioctl_addr >= 27'h40400) && (b3_off[26:12] == 15'd0);
`else
wire boot1 = (ioctl_index[5:0] == 6'h00) && (ioctl_addr[26:13] == 14'h0020);
wire boot2 = (ioctl_index[5:0] == 6'h00) && (ioctl_addr[26:10] == 17'h00108);
wire boot3 = 1'b0;
wire [26:0] b3_off = 27'd0;
`endif

reg         adb_pm_we = 0;
reg   [8:0] adb_pm_waddr;
reg  [11:0] adb_pm_wdata;
always @(posedge clk_sys) begin
	adb_pm_we <= ioctl_wr && ioctl_download && boot2;
	adb_pm_waddr <= ioctl_addr[9:1];
	adb_pm_wdata <= ioctl_dout[11:0];
end

reg         dl_req = 0;
reg  [23:0] dl_addr;
reg  [15:0] dl_data;
wire        dl_ack;
reg         declrom_we = 0, dr_second = 0;
reg         cardrom_we = 0, cr_second = 0;
reg  [11:0] cardrom_waddr;
reg   [7:0] cardrom_wdata, cr_hi;
always @(posedge clk_sys) begin
	cardrom_we <= 0;
	if (ioctl_wr && ioctl_download && boot3) begin
		cardrom_we <= 1; cardrom_waddr <= {b3_off[11:1], 1'b0}; cardrom_wdata <= ioctl_dout[7:0];
		cr_hi <= ioctl_dout[15:8]; cr_second <= 1;
	end else if (cr_second) begin
		cardrom_we <= 1; cardrom_waddr <= {cardrom_waddr[11:1], 1'b1}; cardrom_wdata <= cr_hi; cr_second <= 0;
	end
end
reg  [12:0] declrom_waddr;
reg   [7:0] declrom_wdata, dr_hi;
assign ioctl_wait = dl_req || dr_second || cr_second;

always @(posedge clk_sys) begin
	declrom_we <= 0;
	if (ioctl_wr && ioctl_download && boot0) begin
		dl_req  <= 1;
		dl_addr <= 24'hC00000 + ioctl_addr[18:1];
		dl_data <= {ioctl_dout[7:0], ioctl_dout[15:8]};
	end else if (dl_req && dl_ack) dl_req <= 0;

	if (ioctl_wr && ioctl_download && boot1) begin
		declrom_we <= 1; declrom_waddr <= {ioctl_addr[12:1], 1'b0}; declrom_wdata <= ioctl_dout[7:0];
		dr_hi <= ioctl_dout[15:8]; dr_second <= 1;
	end else if (dr_second) begin
		declrom_we <= 1; declrom_waddr <= {declrom_waddr[12:1], 1'b1}; declrom_wdata <= dr_hi;
		dr_second <= 0;
	end
end

wire [15:0] asc_audio_l, asc_audio_r;

// floppy images: loader, track encoder, written-track decoder, SD writer
wire        flp_reset_n = lock_s[1];
wire        disk_in, img_ds, img_800k, img_tags, img_mfm, img_hd, flp_readonly, flp_loading, disk_eject;
wire  [6:0] disk_cyl, trk_cyl;
wire        trk_valid, trk_side, trk_bit;
wire [17:0] trk_addr;
wire        ld_req, ld_ack, en_req, en_ack;
wire [23:0] ld_addr, en_addr;
wire [15:0] ld_wdata, en_rdata;
wire        dk_req, dk_we, dk_ack;
wire [23:0] dk_addr;
// the IIcx card's VRAM above its block RAM; idle in the SE/30 build
wire        vr_req, vr_we, vr_ack;
wire [22:0] vr_addr;
wire  [3:0] vr_be;
wire [31:0] vr_wdata, vr_rdata;
wire [15:0] dk_wdata, dk_rdata;
wire        disk_wprot = flp_readonly;
wire        trk_we, trk_wbit, arc_done, arc_side, arc_whole;
wire [17:0] trk_cells, arc_start, arc_end;
wire        enc_hold, enc_idle, dec_bit, ds_eff, flp_dc42;
wire [18:0] dec_addr;
wire  [5:0] hdr_addr;
wire [15:0] hdr_data;
wire [12:0] flp_blks;
wire        de_req, de_ack, wr_req, wr_ack, cm_done, cm_ready;
wire [23:0] de_addr, wr_addr;
wire [15:0] de_wdata, wr_rdata;
wire [11:0] cm_blk;
wire        disk2_in, img2_ds, img2_800k, img2_tags, img2_mfm, img2_hd, flp2_readonly, flp2_loading, disk2_eject;
wire  [6:0] disk2_cyl, trk2_cyl;
wire        trk2_valid, trk2_side, trk2_bit;
wire [17:0] trk2_addr;
wire        ld2_req, ld2_ack, en2_req, en2_ack;
wire [23:0] ld2_addr, en2_addr;
wire [15:0] ld2_wdata, en2_rdata;
wire [15:0] dbg_fdhd2;
wire        disk2_wprot = flp2_readonly;
wire        trk2_we, trk2_wbit, arc2_done, arc2_side, arc2_whole;
wire [17:0] trk2_cells, arc2_start, arc2_end;
wire        de2_req, de2_ack, wr2_req, wr2_ack;
wire [23:0] de2_addr, wr2_addr;
wire [15:0] de2_wdata, wr2_rdata;
wire        enc2_hold, enc2_idle, dec2_bit, ds2_eff, flp2_dc42, cm2_done, cm2_ready;
wire [18:0] dec2_addr;
wire  [5:0] hdr2_addr;
wire [15:0] hdr2_data;
wire [12:0] flp2_blks;
wire [11:0] cm2_blk;

se30_flp_loader flp_loader
(
	.clk(clk_sys), .reset_n(flp_reset_n),
	.img_mounted(img_mounted[0]), .img_size(img_size), .img_readonly(img_readonly),
	.sd_lba(flp_sd_lba), .sd_rd(sd_rd[0]), .sd_ack(sd_ack[0]),
	.sd_buff_addr(sd_buff_addr[7:0]), .sd_buff_dout(sd_buff_dout), .sd_buff_wr(sd_buff_wr),
	.mem_req(ld_req), .mem_addr(ld_addr), .mem_wdata(ld_wdata), .mem_ack(ld_ack),
	.eject(disk_eject), .mac_reset_n(machine_reset_n),
	.disk_in(disk_in), .img_ds(img_ds), .img_800k(img_800k), .img_tags(img_tags),
	.img_mfm(img_mfm), .img_hd(img_hd),
	.readonly(flp_readonly), .loading(flp_loading),
	.hdr_addr(hdr_addr), .hdr_data(hdr_data), .is_dc42(flp_dc42), .file_blks(flp_blks),
	.dbg()
);

se30_flp_encoder flp_encoder
(
	.clk(clk_sys), .reset_n(flp_reset_n),
	.disk_in(disk_in), .img_ds(ds_eff), .img_tags(img_tags), .img_800k(img_800k),
	.img_mfm(img_mfm), .img_hd(img_hd),
	.cyl(disk_cyl), .trk_cyl(trk_cyl), .trk_valid(trk_valid),
	.trk_addr(trk_addr), .trk_side(trk_side), .trk_bit(trk_bit),
	.trk_we(trk_we), .trk_wbit(trk_wbit), .hold(enc_hold), .dec_addr(dec_addr), .dec_bit(dec_bit), .enc_idle(enc_idle),
	.mem_req(en_req), .mem_addr(en_addr), .mem_rdata(en_rdata), .mem_ack(en_ack),
	.dbg()
);

se30_flp_decoder flp_decoder
(
	.clk(clk_sys), .reset_n(flp_reset_n),
	.disk_in(disk_in), .loading(flp_loading), .write_ok(!disk_wprot),
	.img_ds(img_ds), .img_800k(img_800k), .img_tags(img_tags), .img_mfm(img_mfm), .img_hd(img_hd), .ds_eff(ds_eff),
	.arc_done(arc_done), .arc_side(arc_side), .arc_start(arc_start), .arc_end(arc_end),
	.arc_whole(arc_whole), .trk_cells(trk_cells), .cyl(disk_cyl),
	.dec_addr(dec_addr), .dec_bit(dec_bit), .enc_idle(enc_idle), .hold(enc_hold),
	.mem_req(de_req), .mem_addr(de_addr), .mem_wdata(de_wdata), .mem_ack(de_ack),
	.cm_done(cm_done), .cm_blk(cm_blk), .cm_ready(cm_ready),
	.dbg()
);

se30_flp_sdwriter flp_sdwriter
(
	.clk(clk_sys), .reset_n(flp_reset_n),
	.img_mounted(img_mounted[0]), .loading(flp_loading), .write_ok(!disk_wprot),
	.dc42(flp_dc42), .img_tags(img_tags), .img_800k(img_800k), .file_blks(flp_blks),
	.cm_done(cm_done), .cm_blk(cm_blk), .cm_ready(cm_ready),
	.flush_req(disk_eject),
	.hdr_addr(hdr_addr), .hdr_data(hdr_data),
	.mem_req(wr_req), .mem_addr(wr_addr), .mem_rdata(wr_rdata), .mem_ack(wr_ack),
	.sd_lba(flp_wr_lba), .sd_wr(flp_sd_wr), .sd_ack(sd_ack[0]),
	.sd_buff_addr(sd_buff_addr[7:0]), .sd_buff_din(flp_sd_din),
	.busy(), .dbg()
);

generate if (EXT_DRIVE) begin : ext
se30_flp_loader #(.BASE(24'h900000)) flp2_loader
(
	.clk(clk_sys), .reset_n(flp_reset_n),
	.img_mounted(img_mounted[1]), .img_size(img_size), .img_readonly(img_readonly),
	.sd_lba(flp2_sd_lba), .sd_rd(sd_rd[1]), .sd_ack(sd_ack[1]),
	.sd_buff_addr(sd_buff_addr[7:0]), .sd_buff_dout(sd_buff_dout), .sd_buff_wr(sd_buff_wr),
	.mem_req(ld2_req), .mem_addr(ld2_addr), .mem_wdata(ld2_wdata), .mem_ack(ld2_ack),
	.eject(disk2_eject), .mac_reset_n(machine_reset_n),
	.disk_in(disk2_in), .img_ds(img2_ds), .img_800k(img2_800k), .img_tags(img2_tags),
	.img_mfm(img2_mfm), .img_hd(img2_hd),
	.readonly(flp2_readonly), .loading(flp2_loading),
	.hdr_addr(hdr2_addr), .hdr_data(hdr2_data), .is_dc42(flp2_dc42), .file_blks(flp2_blks),
	.dbg()
);

se30_flp_encoder #(.BASE(24'h900000)) flp2_encoder
(
	.clk(clk_sys), .reset_n(flp_reset_n),
	.disk_in(disk2_in), .img_ds(ds2_eff), .img_tags(img2_tags), .img_800k(img2_800k),
	.img_mfm(img2_mfm), .img_hd(img2_hd),
	.cyl(disk2_cyl), .trk_cyl(trk2_cyl), .trk_valid(trk2_valid),
	.trk_addr(trk2_addr), .trk_side(trk2_side), .trk_bit(trk2_bit),
	.trk_we(trk2_we), .trk_wbit(trk2_wbit), .hold(enc2_hold), .dec_addr(dec2_addr), .dec_bit(dec2_bit), .enc_idle(enc2_idle),
	.mem_req(en2_req), .mem_addr(en2_addr), .mem_rdata(en2_rdata), .mem_ack(en2_ack),
	.dbg()
);

se30_flp_decoder #(.BASE(24'h900000)) flp2_decoder
(
	.clk(clk_sys), .reset_n(flp_reset_n),
	.disk_in(disk2_in), .loading(flp2_loading), .write_ok(!disk2_wprot),
	.img_ds(img2_ds), .img_800k(img2_800k), .img_tags(img2_tags), .img_mfm(img2_mfm), .img_hd(img2_hd), .ds_eff(ds2_eff),
	.arc_done(arc2_done), .arc_side(arc2_side), .arc_start(arc2_start), .arc_end(arc2_end),
	.arc_whole(arc2_whole), .trk_cells(trk2_cells), .cyl(disk2_cyl),
	.dec_addr(dec2_addr), .dec_bit(dec2_bit), .enc_idle(enc2_idle), .hold(enc2_hold),
	.mem_req(de2_req), .mem_addr(de2_addr), .mem_wdata(de2_wdata), .mem_ack(de2_ack),
	.cm_done(cm2_done), .cm_blk(cm2_blk), .cm_ready(cm2_ready),
	.dbg()
);

se30_flp_sdwriter #(.BASE(24'h900000)) flp2_sdwriter
(
	.clk(clk_sys), .reset_n(flp_reset_n),
	.img_mounted(img_mounted[1]), .loading(flp2_loading), .write_ok(!disk2_wprot),
	.dc42(flp2_dc42), .img_tags(img2_tags), .img_800k(img2_800k), .file_blks(flp2_blks),
	.cm_done(cm2_done), .cm_blk(cm2_blk), .cm_ready(cm2_ready),
	.flush_req(disk2_eject),
	.hdr_addr(hdr2_addr), .hdr_data(hdr2_data),
	.mem_req(wr2_req), .mem_addr(wr2_addr), .mem_rdata(wr2_rdata), .mem_ack(wr2_ack),
	.sd_lba(flp2_wr_lba), .sd_wr(flp2_sd_wr), .sd_ack(sd_ack[1]),
	.sd_buff_addr(sd_buff_addr[7:0]), .sd_buff_din(flp2_sd_din),
	.busy(), .dbg()
);
end else begin : noext
assign flp2_sd_lba   = 32'd0;
assign sd_rd[1]      = 1'b0;
assign disk2_in      = 1'b0;
assign img2_ds       = 1'b0;
assign img2_800k     = 1'b0;
assign img2_tags     = 1'b0;
assign img2_mfm      = 1'b0;
assign img2_hd       = 1'b0;
assign flp2_readonly = 1'b0;
assign flp2_loading  = 1'b0;
assign ld2_req       = 1'b0;
assign ld2_addr      = 24'd0;
assign ld2_wdata     = 16'd0;
assign en2_req       = 1'b0;
assign en2_addr      = 24'd0;
assign trk2_cyl      = 7'd0;
assign trk2_valid    = 1'b0;
assign trk2_bit      = 1'b0;
assign flp2_wr_lba   = 32'd0;
assign flp2_sd_wr    = 1'b0;
assign flp2_sd_din   = 16'd0;
assign de2_req       = 1'b0;
assign de2_addr      = 24'd0;
assign de2_wdata     = 16'd0;
assign wr2_req       = 1'b0;
assign wr2_addr      = 24'd0;
end endgenerate

se30_flp_dkmux flp_dkmux
(
	.clk(clk_sys), .reset_n(flp_reset_n),
	.ld0_req(ld_req), .ld0_addr(ld_addr), .ld0_wdata(ld_wdata), .ld0_ack(ld_ack),
	.en0_req(en_req), .en0_addr(en_addr), .en0_rdata(en_rdata), .en0_ack(en_ack),
	.ld1_req(ld2_req), .ld1_addr(ld2_addr), .ld1_wdata(ld2_wdata), .ld1_ack(ld2_ack),
	.en1_req(en2_req), .en1_addr(en2_addr), .en1_rdata(en2_rdata), .en1_ack(en2_ack),
	.de0_req(de_req), .de0_addr(de_addr), .de0_wdata(de_wdata), .de0_ack(de_ack),
	.wr0_req(wr_req), .wr0_addr(wr_addr), .wr0_rdata(wr_rdata), .wr0_ack(wr_ack),
	.de1_req(de2_req), .de1_addr(de2_addr), .de1_wdata(de2_wdata), .de1_ack(de2_ack),
	.wr1_req(wr2_req), .wr1_addr(wr2_addr), .wr1_rdata(wr2_rdata), .wr1_ack(wr2_ack),
	.dk_req(dk_req), .dk_we(dk_we), .dk_addr(dk_addr), .dk_wdata(dk_wdata), .dk_rdata(dk_rdata), .dk_ack(dk_ack)
);

// SDRAM
wire        mem_start, mem_req, mem_we, mem_ack;
wire [24:0] mem_addr;
wire  [3:0] mem_be;
wire [31:0] mem_wdata, mem_rdata;

se30_sdram #(.TR_READS_LOG2(12)) sdram
(
	.clk(clk_mem), .clk_sdc(clk_sdc), .clk_capa(clk_capa), .clk_capb(clk_capb), .phi(phi), .reset_n(pll_locked),
	.ready(sdram_ready), .cap_sel(), .cap_ok(), .cap_fail_a(), .cap_fail_b(),
	.c1_ok(c1_ok), .c1_fail(),
	.cpu_start(mem_start), .cpu_req(mem_req), .cpu_we(mem_we), .cpu_addr(mem_addr),
	.cpu_be(mem_be), .cpu_wdata(mem_wdata),
	.cpu_rdata(mem_rdata), .cpu_ack(mem_ack),
	.dl_req(dl_req), .dl_addr(dl_addr), .dl_data(dl_data), .dl_ack(dl_ack),
	.dk_req(dk_req), .dk_we(dk_we), .dk_addr(dk_addr), .dk_wdata(dk_wdata), .dk_rdata(dk_rdata), .dk_ack(dk_ack),
	.vr_req(vr_req), .vr_we(vr_we), .vr_addr(vr_addr), .vr_be(vr_be), .vr_wdata(vr_wdata), .vr_rdata(vr_rdata), .vr_ack(vr_ack),
	.raw_req(1'b0), .raw_ctl(64'd0), .raw_addr(24'd0), .raw_chip(1'b0), .raw_ack(),
	.dbg_dqm_force(1'b0),
	.sd_clk(SDRAM_CLK), .sd_cke(SDRAM_CKE), .sd_addr(SDRAM_A), .sd_ba(SDRAM_BA), .sd_dq(SDRAM_DQ),
	.sd_dqm({SDRAM_DQMH, SDRAM_DQML}), .sd_cs_n(SDRAM_nCS), .sd_ras_n(SDRAM_nRAS),
	.sd_cas_n(SDRAM_nCAS), .sd_we_n(SDRAM_nWE)
);

// the logic board
wire        vidout, hsync_n, vsync_n, hblank, vblank;
wire [23:0] rgb;
wire [63:0] dbg_swim;
// the OSD's "Mouse speed": the mouse's counts divided by 1, 2, 4 or 8
se30_mouse_speed mouse_speed (.clk(clk_sys), .speed(status[7:6]), .ps2_in(ps2_mouse), .ps2_out(ps2_mouse_s));

se30_machine #(.EXT_DRIVE(EXT_DRIVE), .CDROM_EN(CDROM_EN), .IICX(IICX)) machine
(
	.clk(clk_sys), .phi1(phi1), .phi2(phi2), .reset_n(machine_reset_n), .ram_size(ram_size),
	.mem_start(mem_start), .mem_req(mem_req), .mem_we(mem_we), .mem_addr(mem_addr),
	.mem_be(mem_be), .mem_wdata(mem_wdata), .mem_rdata(mem_rdata), .mem_ack(mem_ack),
	.declrom_we(declrom_we), .declrom_waddr(declrom_waddr), .declrom_wdata(declrom_wdata),
	.cardrom_we(cardrom_we), .cardrom_waddr(cardrom_waddr), .cardrom_wdata(cardrom_wdata), .clk_pix(clk_pix),
	.poweroff_req(poweroff_req),
	.vr_req(vr_req), .vr_we(vr_we), .vr_addr(vr_addr), .vr_be(vr_be), .vr_wdata(vr_wdata), .vr_rdata(vr_rdata), .vr_ack(vr_ack),
	.vidout(vidout), .rgb(rgb), .hsync_n(hsync_n), .vsync_n(vsync_n), .hblank(hblank), .vblank(vblank),
	.dbg_tr_addr(10'd0), .dbg_coff({status[13], status[13] | status[12]}),
	.nmi_n(1'b1),
	.pace_en(1'b1),
	.ps2_key(ps2_key), .ps2_mouse(ps2_mouse_s), .timestamp(TIMESTAMP),
	.pram_h_we(pram_h_we), .pram_h_addr(pram_h_addr), .pram_h_wdata(pram_h_wdata), .pram_h_raddr(pram_h_raddr),
	.pram_h_rdata(pram_h_rdata), .pram_wr(pram_wr),
	.adb_pm_we(adb_pm_we), .adb_pm_waddr(adb_pm_waddr), .adb_pm_wdata(adb_pm_wdata),
	.disk_in(disk_in), .disk_eject(disk_eject), .disk_cyl(disk_cyl), .trk_cyl(trk_cyl), .trk_valid(trk_valid),
	.trk_addr(trk_addr), .trk_side(trk_side), .trk_bit(trk_bit),
	.disk_wprot(disk_wprot), .disk_hd(img_hd), .trk_we(trk_we), .trk_wbit(trk_wbit), .trk_cells(trk_cells),
	.arc_done(arc_done), .arc_side(arc_side), .arc_start(arc_start), .arc_end(arc_end), .arc_whole(arc_whole),
	.disk2_in(disk2_in), .disk2_eject(disk2_eject), .disk2_cyl(disk2_cyl), .trk2_cyl(trk2_cyl), .trk2_valid(trk2_valid),
	.trk2_addr(trk2_addr), .trk2_side(trk2_side), .trk2_bit(trk2_bit),
	.disk2_wprot(disk2_wprot), .disk2_hd(img2_hd), .trk2_we(trk2_we), .trk2_wbit(trk2_wbit), .trk2_cells(trk2_cells),
	.arc2_done(arc2_done), .arc2_side(arc2_side), .arc2_start(arc2_start), .arc2_end(arc2_end), .arc2_whole(arc2_whole),
	.dbg_swim(dbg_swim), .dbg_fdhd2(dbg_fdhd2),
	.audio_l(asc_audio_l), .audio_r(asc_audio_r),
	.scsi_img_mounted(img_mounted[4:2]), .scsi_img_blocks(img_size[40:9]),
	.scsi_io_lba(scsi_io_lba), .scsi_io_rd(scsi_io_rd), .scsi_io_wr(scsi_io_wr), .scsi_io_blk_cnt(scsi_io_blk_cnt), .scsi_io_ack(sd_ack[4:2]),
	.scsi_sd_buff_addr(sd_buff_addr), .scsi_sd_buff_dout(sd_buff_dout), .scsi_sd_buff_din(scsi_sd_buff_din),
	.scsi_sd_buff_wr(sd_buff_wr),
	.scc_port_in(6'b110_110), .scc_port_out()
);

wire [7:0] fb_r, fb_g, fb_b;
wire       fb_hs, fb_vs, fb_hb, fb_vb;

`ifdef MACIICX
wire       clk_vid = clk_pix;
assign fb_r  = pwr_off ? 8'd0 : rgb[23:16];
assign fb_g  = pwr_off ? 8'd0 : rgb[15:8];
assign fb_b  = pwr_off ? 8'd0 : rgb[7:0];
assign fb_hs = hsync_n;
assign fb_vs = vsync_n;
assign fb_hb = hblank;
assign fb_vb = vblank;
`else
wire       clk_vid = clk_vga2;
se30_vga se30_vga
(
	.clk_sys(clk_sys), .pix_ce(phi1), .hblank(hblank), .vblank(vblank), .pix(rgb[23]),
	.clk_vga(clk_vga2), .blank_all(!machine_reset_n),
	.R(fb_r), .G(fb_g), .B(fb_b), .HSync(fb_hs), .VSync(fb_vs), .HBlank(fb_hb), .VBlank(fb_vb)
);
`endif

wire vga_de;

mist_video #(
	.COLOR_DEPTH     (8),
	.SD_HCNT_WIDTH   (10),
	.OUT_COLOR_DEPTH (VGA_BITS),
	.USE_BLANKS      (1'b1),
`ifdef MACIICX
	.VIDEO_CLEANER   (1'b1),
`endif
	.BIG_OSD         (BIG_OSD)
) vga_video (
	.clk_sys     (clk_vid),
	.SPI_SCK     (SPI_SCK),
	.SPI_SS3     (SPI_SS3),
	.SPI_DI      (SPI_DI),
	.scanlines   (2'b00),
	.ce_divider  (3'd1),
	.scandoubler_disable (1'b1),
	.no_csync    (1'b1),
	.ypbpr       (ypbpr),
	.rotate      (2'b00),
	.blend       (1'b0),
	.R           (fb_r),
	.G           (fb_g),
	.B           (fb_b),
	.HBlank      (fb_hb),
	.VBlank      (fb_vb),
	.HSync       (fb_hs),
	.VSync       (fb_vs),
	.VGA_R       (VGA_R),
	.VGA_G       (VGA_G),
	.VGA_B       (VGA_B),
	.VGA_VS      (VGA_VS),
	.VGA_HS      (VGA_HS),
	.VGA_HB      (),
	.VGA_VB      (),
	.VGA_DE      (vga_de)
);

`ifdef USE_HDMI
i2c_master #(.CLK_Freq(31_333_333)) i2c_master
(
	.CLK         (clk_sys),
	.I2C_START   (i2c_start),
	.I2C_READ    (i2c_read),
	.I2C_ADDR    (i2c_addr),
	.I2C_SUBADDR (i2c_subaddr),
	.I2C_WDATA   (i2c_dout),
	.I2C_RDATA   (i2c_din),
	.I2C_END     (i2c_end),
	.I2C_ACK     (i2c_ack),
	.I2C_SCL     (HDMI_SCL),
	.I2C_SDA     (HDMI_SDA)
);

`ifdef MACIICX
assign HDMI_R  = VGA_R;
assign HDMI_G  = VGA_G;
assign HDMI_B  = VGA_B;
assign HDMI_HS = VGA_HS;
assign HDMI_VS = VGA_VS;
assign HDMI_DE = vga_de;
`else
mist_video #(
	.COLOR_DEPTH     (8),
	.SD_HCNT_WIDTH   (10),
	.OSD_COLOR       (3'b011),
	.USE_BLANKS      (1'b1),
	.OUT_COLOR_DEPTH (8),
	.BIG_OSD         (BIG_OSD),
	.VIDEO_CLEANER   (1'b1)
) hdmi_video (
	.clk_sys     (clk_vid),
	.SPI_SCK     (SPI_SCK),
	.SPI_SS3     (SPI_SS3),
	.SPI_DI      (SPI_DI),
	.scanlines   (2'b00),
	.ce_divider  (3'd1),
	.scandoubler_disable (1'b1),
	.no_csync    (1'b1),
	.ypbpr       (1'b0),
	.rotate      (2'b00),
	.blend       (1'b0),
	.R           (fb_r),
	.G           (fb_g),
	.B           (fb_b),
	.HBlank      (fb_hb),
	.VBlank      (fb_vb),
	.HSync       (fb_hs),
	.VSync       (fb_vs),
	.VGA_R       (HDMI_R),
	.VGA_G       (HDMI_G),
	.VGA_B       (HDMI_B),
	.VGA_VS      (HDMI_VS),
	.VGA_HS      (HDMI_HS),
	.VGA_HB      (),
	.VGA_VB      (),
	.VGA_DE      (HDMI_DE)
);
`endif

`ifdef MACIICX
assign HDMI_PCLK = ~clk_pix;
`else
assign HDMI_PCLK = clk_vga2;
`endif
`else
assign i2c_din = 8'hFF;
assign i2c_end = 1'b1;
assign i2c_ack = 1'b0;
`endif

reg [16:0] sd_acc_l = 17'd0, sd_acc_r = 17'd0;
always @(posedge clk_sys) begin
	sd_acc_l <= {1'b0, sd_acc_l[15:0]} + {1'b0, ~asc_audio_l[15], asc_audio_l[14:0]};
	sd_acc_r <= {1'b0, sd_acc_r[15:0]} + {1'b0, ~asc_audio_r[15], asc_audio_r[14:0]};
end
assign AUDIO_L = sd_acc_l[16];
assign AUDIO_R = sd_acc_r[16];

`ifdef I2S_AUDIO
i2s #(.AUDIO_DW(16)) i2s
(
	.reset      (1'b0),
	.clk        (clk_sys),
	.clk_rate   (32'd31_333_333),
	.sclk       (I2S_BCK),
	.lrclk      (I2S_LRCK),
	.sdata      (I2S_DATA),
	.left_chan  (asc_audio_l),
	.right_chan (asc_audio_r)
);
`ifdef I2S_AUDIO_HDMI
assign HDMI_MCLK  = 0;
assign HDMI_BCK   = I2S_BCK;
assign HDMI_LRCK  = I2S_LRCK;
assign HDMI_SDATA = I2S_DATA;
`endif
`endif

`ifdef SPDIF_AUDIO
spdif spdif
(
	.rst_i        (1'b0),
	.clk_i        (clk_sys),
	.clk_rate_i   (32'd31_333_333),
	.spdif_o      (SPDIF),
	.sample_i     ({asc_audio_r, asc_audio_l}),
	.sample_req_o ()
);
`endif

assign LED = ~(dbg_swim[15] | dbg_fdhd2[15] | m_ack_any | ioctl_download);

endmodule
