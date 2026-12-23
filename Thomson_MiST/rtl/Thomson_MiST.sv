//============================================================================
//  Thomson TO/MO computers
//  MiSTer core by DO (https://github.com/MiSTer-devel/Thomson-TOMO_MiSTer)
//
//  This program is free software; you can redistribute it and/or modify it
//  under the terms of the GNU General Public License as published by the Free
//  Software Foundation; either version 2 of the License, or (at your option)
//  any later version.
//
//  This program is distributed in the hope that it will be useful, but WITHOUT
//  ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or
//  FITNESS FOR A PARTICULAR PURPOSE.  See the GNU General Public License for
//  more details.
//============================================================================

module Thomson_MiST
(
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
	input         HDMI_INT,
	inout         HDMI_SDA,
	inout         HDMI_SCL,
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
	input         UART_RX,
	output        UART_TX
);

`ifdef USE_QSPI
localparam bit QSPI = 1;
assign QDAT = 4'hZ;
`else
localparam bit QSPI = 0;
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
`ifdef USE_QSPI
localparam FIFO_AW = 16;
`else
localparam FIFO_AW = 9;
`endif

`ifdef DUAL_SDRAM
assign SDRAM2_A = 13'hZZZZ;
assign SDRAM2_BA = 0;
assign SDRAM2_DQML = 0;
assign SDRAM2_DQMH = 0;
assign SDRAM2_CKE = 0;
assign SDRAM2_CLK = 0;
assign SDRAM2_nCS = 1;
assign SDRAM2_DQ = 16'hZZZZ;
assign SDRAM2_nCAS = 1;
assign SDRAM2_nRAS = 1;
assign SDRAM2_nWE = 1;
`endif

assign UART_TX = 1'b1;

`include "build_id.v"

localparam CONF_STR = {
	"TOMO;;",
	"F0,ROM,Load ROM;",
	"F1,BINROM,Load cartridge;",
	"F2,WAV,Load tape;",
	"F3,FD,Load floppy;",
	`SEP
	"OM,Floppy,On,Off;",
	"O13,Model,Auto,MO5,MO6,TO7,TO770,TO8,TO9,TO9+;",
	"OH,Mouse,LightPen,Mouse;",
	"OK,CPU,VHDL,Verilog;",
	"OAB,Speed,1MHz (normal),2MHz,4MHz;",
	"OCD,Cursor,Off,White,Black,Red;",
	"OL,Bar (tape+disk),On,Off;",
	"OE,Border,On,Off;",
	"O89,Scanlines,Off,25%,50%,75%;",
	"OF,Blend,Off,On;",
	`SEP
	"TG,Rewind Tape;",
	"T0,Reset;",
	"V,v",`BUILD_DATE
};

wire [63:0] status;
wire        menureset = status[0];
wire  [2:0] modsel    = status[3:1];
wire  [1:0] scanlines = status[9:8];
wire  [1:0] cursor    = status[13:12];
wire        nobord    = status[14];
wire        blend     = status[15];
wire        rewind    = status[16];
wire        mouse     = status[17];
wire        cputype   = status[20];
wire        bar       = ~status[21];
wire        flopex    = ~status[22];
wire  [1:0] speed     = status[11:10] & {2{~cputype}};

///////////////////////   CLOCKS   ///////////////////////////////

wire clk_sys, clk_ram;
wire pll_locked;

pll pll
(
	.inclk0(CLOCK_27),
	.areset(1'b0),
	.c0(clk_sys),
	.c1(clk_ram),
	.locked(pll_locked)
);

assign SDRAM_CLK = clk_ram;

///////////////////////   MIST IO   //////////////////////////////

wire  [1:0] buttons;
wire [31:0] joystick_0, joystick_1;
wire        scandoubler_disable;
wire        ypbpr;
wire        no_csync;
wire        key_strobe, key_pressed, key_extended;
wire  [7:0] key_code;
wire        mouse_strobe;
wire  [8:0] mouse_x, mouse_y;
wire  [7:0] mouse_flags;
wire        capslock;
`ifdef USE_HDMI
wire        i2c_start;
wire        i2c_read;
wire  [6:0] i2c_addr;
wire  [7:0] i2c_subaddr;
wire  [7:0] i2c_dout;
wire  [7:0] i2c_din;
wire        i2c_ack;
wire        i2c_end;
`endif

user_io #(
	.STRLEN($size(CONF_STR)>>3),
	.FEATURES(32'h0 | (QSPI << 2) | (BIG_OSD << 13) | (HDMI << 14)))
user_io(
	.clk_sys        (clk_sys        ),
	.clk_sd         (clk_sys        ),
	.conf_str       (CONF_STR       ),
	.SPI_CLK        (SPI_SCK        ),
	.SPI_SS_IO      (CONF_DATA0     ),
	.SPI_MISO       (SPI_DO         ),
	.SPI_MOSI       (SPI_DI         ),
	.buttons        (buttons        ),
	.scandoubler_disable (scandoubler_disable),
	.ypbpr          (ypbpr          ),
	.no_csync       (no_csync       ),
`ifdef USE_HDMI
	.i2c_start      (i2c_start      ),
	.i2c_read       (i2c_read       ),
	.i2c_addr       (i2c_addr       ),
	.i2c_subaddr    (i2c_subaddr    ),
	.i2c_dout       (i2c_dout       ),
	.i2c_din        (i2c_din        ),
	.i2c_ack        (i2c_ack        ),
	.i2c_end        (i2c_end        ),
`endif
	.key_strobe     (key_strobe     ),
	.key_pressed    (key_pressed    ),
	.key_extended   (key_extended   ),
	.key_code       (key_code       ),
	.mouse_strobe   (mouse_strobe   ),
	.mouse_x        (mouse_x        ),
	.mouse_y        (mouse_y        ),
	.mouse_flags    (mouse_flags    ),
	.joystick_0     (joystick_0     ),
	.joystick_1     (joystick_1     ),
	.status         (status         )
);

reg [10:0] ps2_key = 0;
reg [24:0] ps2_mouse = 0;

always @(posedge clk_sys) begin
	if (key_strobe)   ps2_key   <= {~ps2_key[10], key_pressed, key_extended, key_code};
	if (mouse_strobe) ps2_mouse <= {~ps2_mouse[24], mouse_y[7:0], mouse_x[7:0], mouse_flags};
end

wire        dl_download;
wire  [7:0] dl_index;
wire        dl_wr;
wire  [7:0] dl_dout;

wire        spi_wr;
wire  [7:0] spi_dout;

data_io data_io(
	.clk_sys        (clk_sys        ),
	.SPI_SCK        (SPI_SCK        ),
	.SPI_SS2        (SPI_SS2        ),
	.SPI_SS4        (1'b1           ),
	.SPI_DI         (SPI_DI         ),
	.clkref_n       (1'b0           ),
	.ioctl_download (dl_download    ),
	.ioctl_index    (dl_index       ),
	.ioctl_wr       (spi_wr         ),
	.ioctl_dout     (spi_dout       )
);

`ifdef USE_QSPI
wire        qspi_wr;
wire  [7:0] qspi_dout;

qspi_rx qspi_rx(
	.clk_sys        (clk_sys        ),
	.QCSn           (QCSn           ),
	.QSCK           (QSCK           ),
	.QDAT           (QDAT           ),
	.wr             (qspi_wr        ),
	.dout           (qspi_dout      )
);

assign dl_wr   = spi_wr | qspi_wr;
assign dl_dout = qspi_wr ? qspi_dout : spi_dout;
`else
assign dl_wr   = spi_wr;
assign dl_dout = spi_dout;
`endif

wire        ioctl_download;
wire  [7:0] ioctl_index;
wire        ioctl_wr;
wire [24:0] ioctl_addr;
wire  [7:0] ioctl_dout;
wire        ioctl_wait;

ioctl_fifo #(.AW(FIFO_AW)) ioctl_fifo(
	.clk            (clk_sys        ),
	.dl_download    (dl_download    ),
	.dl_index       (dl_index       ),
	.dl_wr          (dl_wr          ),
	.dl_dout        (dl_dout        ),
	.ioctl_download (ioctl_download ),
	.ioctl_index    (ioctl_index    ),
	.ioctl_wr       (ioctl_wr       ),
	.ioctl_addr     (ioctl_addr     ),
	.ioctl_dout     (ioctl_dout     ),
	.ioctl_wait     (ioctl_wait     )
);

assign LED = ~(ioctl_download | capslock);

///////////////////////   MACHINE   //////////////////////////////

wire  [7:0] r, g, b;
wire        hs, vs, hblank, vblank;
wire [15:0] audio_l, audio_r;

tomo_core tomo_core
(
	.sysclk(clk_sys),
	.pll_locked(pll_locked),
	.reset(buttons[1]),
	.menureset(menureset),

	.cputype(cputype),
	.modsel(modsel),
	.kbdsel(2'b00),
	.kbdmode(2'b00),
	.flopex(flopex),
	.mouse(mouse),

	.nobord(nobord),
	.cursor(cursor),
	.bar(bar),

	.rewind(rewind),
	.speed(speed),
	.capslock(capslock),

	.clk_video(),
	.ce_pixel(),
	.vga_r(r),
	.vga_g(g),
	.vga_b(b),
	.vga_hs(hs),
	.vga_vs(vs),
	.vga_de(),
	.vga_hb(hblank),
	.vga_vb(vblank),

	.audio_l(audio_l),
	.audio_r(audio_r),

	.ps2_key(ps2_key),
	.ps2_mouse(ps2_mouse),
	.joystick_0(joystick_0),
	.joystick_1(joystick_1),

	.sdram_dq(SDRAM_DQ),
	.sdram_a(SDRAM_A),
	.sdram_dqml(SDRAM_DQML),
	.sdram_dqmh(SDRAM_DQMH),
	.sdram_ba(SDRAM_BA),
	.sdram_ncs(SDRAM_nCS),
	.sdram_nwe(SDRAM_nWE),
	.sdram_nras(SDRAM_nRAS),
	.sdram_ncas(SDRAM_nCAS),
	.sdram_cke(SDRAM_CKE),

	.ioctl_download(ioctl_download),
	.ioctl_index(ioctl_index),
	.ioctl_wr(ioctl_wr),
	.ioctl_addr(ioctl_addr),
	.ioctl_dout(ioctl_dout),
	.ioctl_wait(ioctl_wait)
);

///////////////////////   VIDEO   ////////////////////////////////

mist_video #(
	.COLOR_DEPTH(VGA_BITS),
	.SD_HCNT_WIDTH(10),
	.OUT_COLOR_DEPTH(VGA_BITS),
	.USE_BLANKS(1'b1),
	.BIG_OSD(BIG_OSD))
mist_video(
	.clk_sys        (clk_sys        ),
	.SPI_SCK        (SPI_SCK        ),
	.SPI_SS3        (SPI_SS3        ),
	.SPI_DI         (SPI_DI         ),
	.R              (r[7 -:VGA_BITS]),
	.G              (g[7 -:VGA_BITS]),
	.B              (b[7 -:VGA_BITS]),
	.HBlank         (hblank         ),
	.VBlank         (vblank         ),
	.HSync          (~hs            ),
	.VSync          (~vs            ),
	.VGA_R          (VGA_R          ),
	.VGA_G          (VGA_G          ),
	.VGA_B          (VGA_B          ),
	.VGA_VS         (VGA_VS         ),
	.VGA_HS         (VGA_HS         ),
	.ce_divider     (3'd3           ),
	.rotate         (2'b00          ),
	.blend          (blend          ),
	.scandoubler_disable(scandoubler_disable),
	.scanlines      (scanlines      ),
	.ypbpr          (ypbpr          ),
	.no_csync       (no_csync       )
);

`ifdef USE_HDMI
i2c_master #(64_000_000) i2c_master (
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

mist_video #(
	.COLOR_DEPTH(8),
	.SD_HCNT_WIDTH(10),
	.OUT_COLOR_DEPTH(8),
	.USE_BLANKS(1'b1),
	.BIG_OSD(BIG_OSD),
	.VIDEO_CLEANER(1'b1))
hdmi_video(
	.clk_sys        (clk_sys        ),
	.SPI_SCK        (SPI_SCK        ),
	.SPI_SS3        (SPI_SS3        ),
	.SPI_DI         (SPI_DI         ),
	.R              (r              ),
	.G              (g              ),
	.B              (b              ),
	.HBlank         (hblank         ),
	.VBlank         (vblank         ),
	.HSync          (~hs            ),
	.VSync          (~vs            ),
	.VGA_R          (HDMI_R         ),
	.VGA_G          (HDMI_G         ),
	.VGA_B          (HDMI_B         ),
	.VGA_VS         (HDMI_VS        ),
	.VGA_HS         (HDMI_HS        ),
	.VGA_DE         (HDMI_DE        ),
	.ce_divider     (3'd3           ),
	.rotate         (2'b00          ),
	.blend          (blend          ),
	.scandoubler_disable(1'b0       ),
	.scanlines      (scanlines      ),
	.ypbpr          (1'b0           ),
	.no_csync       (1'b1           )
);

assign HDMI_PCLK = clk_sys;
`endif

///////////////////////   AUDIO   ////////////////////////////////

dac #(.C_bits(16)) dac_l(
	.clk_i(clk_sys),
	.res_n_i(1'b1),
	.dac_i({~audio_l[15], audio_l[14:0]}),
	.dac_o(AUDIO_L)
);

dac #(.C_bits(16)) dac_r(
	.clk_i(clk_sys),
	.res_n_i(1'b1),
	.dac_i({~audio_r[15], audio_r[14:0]}),
	.dac_o(AUDIO_R)
);

`ifdef I2S_AUDIO
wire i2s_bck, i2s_lrck, i2s_data;

i2s i2s (
	.reset(1'b0),
	.clk(clk_sys),
	.clk_rate(32'd64_000_000),
	.sclk(i2s_bck),
	.lrclk(i2s_lrck),
	.sdata(i2s_data),
	.left_chan(audio_l),
	.right_chan(audio_r)
);

assign I2S_BCK  = i2s_bck;
assign I2S_LRCK = i2s_lrck;
assign I2S_DATA = i2s_data;
`ifdef I2S_AUDIO_HDMI
assign HDMI_MCLK  = 1'b0;
assign HDMI_BCK   = i2s_bck;
assign HDMI_LRCK  = i2s_lrck;
assign HDMI_SDATA = i2s_data;
`endif
`endif

`ifdef SPDIF_AUDIO
spdif spdif (
	.rst_i(1'b0),
	.clk_i(clk_sys),
	.clk_rate_i(32'd64_000_000),
	.spdif_o(SPDIF),
	.sample_i({audio_r, audio_l})
);
`endif

endmodule
