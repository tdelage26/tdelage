module VirtualBoy_sidi128 (
    input         CLOCK_27,
    output        LED,

    output [7:0]  VGA_R,
    output [7:0]  VGA_G,
    output [7:0]  VGA_B,
    output        VGA_HS,
    output        VGA_VS,

    output        HDMI_RST,
    output [7:0]  HDMI_R,
    output [7:0]  HDMI_G,
    output [7:0]  HDMI_B,
    output        HDMI_HS,
    output        HDMI_VS,
    output        HDMI_DE,
    output        HDMI_PCLK,
    inout         HDMI_SDA,
    inout         HDMI_SCL,
    input         HDMI_INT,
    output        HDMI_MCLK,
    output        HDMI_BCK,
    output        HDMI_LRCK,
    output        HDMI_SDATA,

    input         SPI_SCK,
    inout         SPI_DO,
    input         SPI_DI,
    input         SPI_SS2,
    input         SPI_SS3,
    input         CONF_DATA0,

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

    output        AUDIO_L,
    output        AUDIO_R,
    output        I2S_BCK,
    output        I2S_LRCK,
    output        I2S_DATA
);

`ifdef BIG_OSD
  localparam bit BIG_OSD = 1;
`else
  localparam bit BIG_OSD = 0;
`endif

`include "build_id.v"

localparam CONF_STR = {
    "VBOY;;",
    "F,VB BIN,Load ROM;",
    "F,GBP,Load Palette;",
    "F,VBT,Load Brightness Table;",
    "O35,Color Mode,Natural,Multicolor,Palette,Anaglyph,ColorCode,TriOviz,Custom,Pure Red;",
    "OCE,L Color,Red,Magenta,Blue,Cyan,Green,Yellow,White;",
    "OHJ,R Color,Red,Magenta,Blue,Cyan,Green,Yellow,White;",
    "Of,Use True Black,On,Off;",
    "O78,Eye Drawn,Left,Right,Both,Side by Side;",
    "OPR,Stereo Scale,100%,75%,62.5%,50%,37.5%,25%,12.5%,0%;",
    "OT,Video Timing,Native 50 Hz,Buffered 60 Hz;",
    "OLM,Scanlines,Off,25%,50%,75%;",
    "ON,Blend,Off,On;",
    "Oe,Large SRAM,Off,On;",
    "OU,Mirror Spin-up Delay,Off,On;",
    "O6,Swap Joysticks,No,Yes;",
    "T0,Reset;",
    "V,v1.00.", `BUILD_DATE
};

wire clk_sys;
wire clk_audio;

pll_audio_virtualboy_sidi128 pll_audio (
    .inclk0 ( CLOCK_27  ),
    .c0     ( clk_audio ),
    .locked (           )
);

wire [63:0] status;
wire  [1:0] buttons, switches_io;
wire [31:0] joystick_0, joystick_1;
wire        scandoublerD, ypbpr, no_csync;

wire        i2c_start, i2c_read, i2c_end, i2c_ack;
wire  [6:0] i2c_addr;
wire  [7:0] i2c_subaddr, i2c_dout, i2c_din;

user_io #(
    .STRLEN       ($size(CONF_STR) >> 3),
    .FEATURES     (32'h4000 | ({31'd0, BIG_OSD} << 13))
) user_io (
    .clk_sys             ( clk_sys      ),
    .clk_sd              ( clk_sys      ),
    .conf_str            ( CONF_STR     ),
    .SPI_CLK             ( SPI_SCK      ),
    .SPI_SS_IO           ( CONF_DATA0   ),
    .SPI_MISO            ( SPI_DO       ),
    .SPI_MOSI            ( SPI_DI       ),
    .buttons             ( buttons      ),
    .switches            ( switches_io  ),
    .scandoubler_disable ( scandoublerD ),
    .ypbpr               ( ypbpr        ),
    .no_csync            ( no_csync     ),
    .joystick_0          ( joystick_0   ),
    .joystick_1          ( joystick_1   ),
    .status              ( status       ),
    .i2c_start           ( i2c_start    ),
    .i2c_read            ( i2c_read     ),
    .i2c_addr            ( i2c_addr     ),
    .i2c_subaddr         ( i2c_subaddr  ),
    .i2c_dout            ( i2c_dout     ),
    .i2c_din             ( i2c_din      ),
    .i2c_ack             ( i2c_ack      ),
    .i2c_end             ( i2c_end      )
);

i2c_master #(.CLK_Freq(40_000_000)) i2c_master (
    .CLK         ( clk_sys     ),
    .I2C_START   ( i2c_start   ),
    .I2C_READ    ( i2c_read    ),
    .I2C_ADDR    ( i2c_addr    ),
    .I2C_SUBADDR ( i2c_subaddr ),
    .I2C_WDATA   ( i2c_dout    ),
    .I2C_RDATA   ( i2c_din     ),
    .I2C_END     ( i2c_end     ),
    .I2C_ACK     ( i2c_ack     ),
    .I2C_SCL     ( HDMI_SCL    ),
    .I2C_SDA     ( HDMI_SDA    )
);

assign HDMI_RST = 1'b1;

wire        ioctl_downl;
wire  [7:0] ioctl_index;
wire        ioctl_wr;
wire [26:0] ioctl_addr;
wire  [7:0] ioctl_dout;

data_io data_io (
    .clk_sys        ( clk_sys     ),
    .SPI_SCK        ( SPI_SCK     ),
    .SPI_SS2        ( SPI_SS2     ),
    .SPI_SS4        ( 1'b1        ),
    .SPI_DI         ( SPI_DI      ),
    .SPI_DO         ( SPI_DO      ),
    .QCSn           ( 1'b1        ),
    .QSCK           ( 1'b1        ),
    .QDAT           ( 4'hF        ),
    .clkref_n       ( 1'b0        ),
    .ioctl_download ( ioctl_downl ),
    .ioctl_upload   (             ),
    .ioctl_index    ( ioctl_index ),
    .ioctl_wr       ( ioctl_wr    ),
    .ioctl_addr     ( ioctl_addr  ),
    .ioctl_dout     ( ioctl_dout  ),
    .ioctl_din      ( 8'h00       ),
    .ioctl_fileext  (             ),
    .ioctl_filesize (             ),
    .hdd_clk        ( 1'b0        ),
    .hdd_cmd_req    ( 1'b0        ),
    .hdd_cdda_req   ( 1'b0        ),
    .hdd_dat_req    ( 1'b0        ),
    .hdd_cdda_wr    (             ),
    .hdd_status_wr  (             ),
    .hdd_addr       (             ),
    .hdd_wr         (             ),
    .hdd_data_out   (             ),
    .hdd_data_in    ( 16'h0000    ),
    .hdd_data_rd    (             ),
    .hdd_data_wr    (             ),
    .hdd0_ena       (             ),
    .hdd1_ena       (             )
);

reg        dl_q       = 1'b0;
reg        dl_wr      = 1'b0;
reg [26:0] dl_addr    = 27'd0;
reg [15:0] dl_data    = 16'd0;
reg        dl_half    = 1'b0;
reg        dl_active  = 1'b0;
reg  [7:0] dl_index   = 8'd0;

always @(posedge clk_sys) begin
    dl_q  <= ioctl_downl;
    dl_wr <= 1'b0;

    if (ioctl_downl && !dl_q) begin
        dl_half   <= 1'b0;
        dl_active <= 1'b1;
        case (ioctl_index[5:0])
            6'd2:    dl_index <= 8'd3;
            6'd3:    dl_index <= 8'd4;
            default: dl_index <= 8'd1;
        endcase
    end

    if (ioctl_downl && ioctl_wr) begin
        if (!ioctl_addr[0]) begin
            dl_data[7:0] <= ioctl_dout;
            dl_addr      <= ioctl_addr;
            dl_half      <= 1'b1;
        end else begin
            dl_data[15:8] <= ioctl_dout;
            dl_half       <= 1'b0;
            dl_wr         <= 1'b1;
        end
    end

    if (!ioctl_downl && dl_q) begin
        if (dl_half) begin
            dl_data[15:8] <= 8'hFF;
            dl_half       <= 1'b0;
            dl_wr         <= 1'b1;
        end
    end
    if (!ioctl_downl && !dl_q && !dl_wr) dl_active <= 1'b0;
end

wire [31:0] joy_a = status[6] ? joystick_1 : joystick_0;
wire [31:0] joy_b = status[6] ? joystick_0 : joystick_1;
wire [31:0] joy_core = {
    18'd0,
    joy_a[19] | joy_b[3],
    joy_a[18] | joy_b[2],
    joy_a[17] | joy_b[1],
    joy_a[16] | joy_b[0],
    joy_a[7],
    joy_a[6],
    joy_a[11],
    joy_a[10],
    joy_a[5],
    joy_a[4],
    joy_a[3:0]
};

wire [63:0] core_status = {
    22'd0,
    status[41],
    status[40],
    9'd0,
    status[30],
    status[29],
    1'b1,
    status[27:25],
    5'd0,
    status[19:17],
    2'd0,
    status[14:12],
    1'b1,
    2'd0,
    status[8:7],
    1'b0,
    status[5:3],
    2'd0,
    status[0]
};

wire [150:0] hps_bus = {
    dl_data,
    dl_addr,
    dl_wr,
    dl_index,
    dl_active,
    joy_core,
    buttons,
    core_status
};

wire        core_ce_pix;
wire  [7:0] core_r, core_g, core_b;
wire        core_hs, core_vs, core_de;
wire        core_led;
wire [15:0] audio_l, audio_r;

emu emu (
    .CLK_50M          ( CLOCK_27    ),
    .RESET            ( 1'b0        ),
    .HPS_BUS          ( hps_bus     ),

    .CLK_VIDEO        ( clk_sys     ),
    .CE_PIXEL         ( core_ce_pix ),
    .VIDEO_ARX        (             ),
    .VIDEO_ARY        (             ),
    .VGA_R            ( core_r      ),
    .VGA_G            ( core_g      ),
    .VGA_B            ( core_b      ),
    .VGA_HS           ( core_hs     ),
    .VGA_VS           ( core_vs     ),
    .VGA_DE           ( core_de     ),
    .VGA_F1           (             ),
    .VGA_SL           (             ),
    .VGA_SCALER       (             ),
    .VGA_DISABLE      (             ),
    .HDMI_WIDTH       ( 12'd0       ),
    .HDMI_HEIGHT      ( 12'd0       ),
    .HDMI_FREEZE      (             ),
    .HDMI_BLACKOUT    (             ),
    .HDMI_BOB_DEINT   (             ),

    .LED_USER         ( core_led    ),
    .LED_POWER        (             ),
    .LED_DISK         (             ),
    .BUTTONS          (             ),

    .CLK_AUDIO        ( clk_audio   ),
    .AUDIO_L          ( audio_l     ),
    .AUDIO_R          ( audio_r     ),
    .AUDIO_S          (             ),
    .AUDIO_MIX        (             ),

    .ADC_BUS          (             ),
    .SD_SCK           (             ),
    .SD_MOSI          (             ),
    .SD_MISO          ( 1'b1        ),
    .SD_CS            (             ),
    .SD_CD            ( 1'b1        ),

    .DDRAM_CLK        (             ),
    .DDRAM_BUSY       ( 1'b0        ),
    .DDRAM_BURSTCNT   (             ),
    .DDRAM_ADDR       (             ),
    .DDRAM_DOUT       ( 64'd0       ),
    .DDRAM_DOUT_READY ( 1'b0        ),
    .DDRAM_RD         (             ),
    .DDRAM_DIN        (             ),
    .DDRAM_BE         (             ),
    .DDRAM_WE         (             ),

    .SDRAM_CLK        ( SDRAM_CLK   ),
    .SDRAM_CKE        ( SDRAM_CKE   ),
    .SDRAM_A          ( SDRAM_A     ),
    .SDRAM_BA         ( SDRAM_BA    ),
    .SDRAM_DQ         ( SDRAM_DQ    ),
    .SDRAM_DQML       ( SDRAM_DQML  ),
    .SDRAM_DQMH       ( SDRAM_DQMH  ),
    .SDRAM_nCS        ( SDRAM_nCS   ),
    .SDRAM_nCAS       ( SDRAM_nCAS  ),
    .SDRAM_nRAS       ( SDRAM_nRAS  ),
    .SDRAM_nWE        ( SDRAM_nWE   ),

    .UART_CTS         ( 1'b1        ),
    .UART_RTS         (             ),
    .UART_RXD         ( 1'b1        ),
    .UART_TXD         (             ),
    .UART_DTR         (             ),
    .UART_DSR         ( 1'b1        ),

    .USER_IN          ( 7'h7F       ),
    .USER_OUT         (             ),

    .OSD_STATUS       ( 1'b0        )
);

assign LED = ~dl_active;

reg  [7:0] s_r = 8'd0, s_g = 8'd0, s_b = 8'd0;
reg        s_hs = 1'b0, s_vs = 1'b0, s_de = 1'b0;

reg  [7:0] o_r = 8'd0, o_g = 8'd0, o_b = 8'd0;
reg        o_hs = 1'b0, o_vs = 1'b0, o_hb = 1'b1, o_vb = 1'b1;

reg        s_hs_d = 1'b0, s_vs_d = 1'b0, s_de_d = 1'b0;
reg [10:0] xcnt = 11'd0;
reg  [8:0] lcnt = 9'd0;
reg [10:0] de_beg = 11'd0, de_end = 11'd0;
reg  [8:0] v_beg = 9'd0,  v_end = 9'd0;
reg        line_de = 1'b0, prev_line_de = 1'b0;

reg  [2:0] ce_gap = 3'd0;
reg        sbs_meas = 1'b0, sbs = 1'b0;

wire       s_hs_rise = s_hs & ~s_hs_d;
wire       s_vs_rise = s_vs & ~s_vs_d;
wire [10:0] xcur     = s_hs_rise ? 11'd0 : xcnt;
wire  [8:0] lcnt_cur = !s_hs_rise ? lcnt : (s_vs_rise ? 9'd0 : lcnt + 9'd1);

always @(posedge clk_sys) begin
    if (~&ce_gap) ce_gap <= ce_gap + 3'd1;

    if (core_ce_pix) begin
        ce_gap <= 3'd0;
        if (ce_gap == 3'd1) sbs_meas <= 1'b1;
        if (ce_gap == 3'd3) sbs_meas <= 1'b0;

        s_r  <= core_r;
        s_g  <= core_g;
        s_b  <= core_b;
        s_hs <= core_hs;
        s_vs <= core_vs;
        s_de <= core_de;

        s_hs_d <= s_hs;
        s_vs_d <= s_vs;
        s_de_d <= s_de;
        xcnt   <= xcur + 11'd1;

        if (s_de & ~s_de_d) de_beg <= xcur;
        if (~s_de & s_de_d) de_end <= xcur;
        if (s_de) line_de <= 1'b1;

        if (s_hs_rise) begin
            prev_line_de <= line_de;
            line_de      <= s_de;
            if ( line_de & ~prev_line_de) v_beg <= lcnt;
            if (~line_de &  prev_line_de) v_end <= lcnt;
            lcnt <= s_vs_rise ? 9'd0 : lcnt + 9'd1;
            if (s_vs_rise) sbs <= sbs_meas;
        end

        o_r  <= s_r;
        o_g  <= s_g;
        o_b  <= s_b;
        o_hs <= s_hs;
        o_vs <= s_vs;
        o_hb <= ~((xcur >= de_beg) && (xcur < de_end));
        o_vb <= ~((lcnt_cur >= v_beg) && (lcnt_cur < v_end));
    end
end

mist_dual_video #(
    .COLOR_DEPTH     ( 8        ),
    .SD_HCNT_WIDTH   ( 11       ),
    .OUT_COLOR_DEPTH ( 8        ),
    .USE_BLANKS      ( 1'b1     ),
    .BIG_OSD         ( BIG_OSD  ),
    .VIDEO_CLEANER   ( 1'b1     )
) video (
    .clk_sys             ( clk_sys        ),

    .SPI_SCK             ( SPI_SCK        ),
    .SPI_SS3             ( SPI_SS3        ),
    .SPI_DI              ( SPI_DI         ),

    .scanlines           ( status[22:21]  ),
    .ce_divider          ( sbs ? 4'd1 : 4'd3 ),
    .scandoubler_disable ( scandoublerD   ),
    .rotateonly          ( 1'b0           ),
    .no_csync            ( no_csync       ),
    .ypbpr               ( ypbpr          ),
    .rotate              ( 2'b00          ),
    .rotate_screen       ( 2'b00          ),
    .rotate_hfilter      ( 1'b0           ),
    .rotate_vfilter      ( 1'b0           ),
    .blend               ( status[23]     ),

    .R                   ( o_r            ),
    .G                   ( o_g            ),
    .B                   ( o_b            ),
    .HBlank              ( o_hb           ),
    .VBlank              ( o_vb           ),
    .HSync               ( ~o_hs          ),
    .VSync               ( ~o_vs          ),

    .VGA_R               ( VGA_R          ),
    .VGA_G               ( VGA_G          ),
    .VGA_B               ( VGA_B          ),
    .VGA_VS              ( VGA_VS         ),
    .VGA_HS              ( VGA_HS         ),
    .VGA_HB              (                ),
    .VGA_VB              (                ),
    .VGA_DE              (                ),

    .HDMI_R              ( HDMI_R         ),
    .HDMI_G              ( HDMI_G         ),
    .HDMI_B              ( HDMI_B         ),
    .HDMI_VS             ( HDMI_VS        ),
    .HDMI_HS             ( HDMI_HS        ),
    .HDMI_DE             ( HDMI_DE        ),

    .ram_din             ( 16'h0000       ),
    .ram_dout            (                ),
    .ram_addr            ( 23'd0          ),
    .ram_ds              ( 2'b11          ),
    .ram_req             ( 1'b0           ),
    .ram_we              ( 1'b0           ),
    .ram_ack             (                ),
    .rom_oe              ( 1'b0           ),
    .rom_addr            ( 23'd0          ),
    .rom_dout            (                ),

    .clk_sdram           ( clk_sys        ),
    .sdram_init          ( 1'b1           ),
    .SDRAM_A             (                ),
    .SDRAM_DQ            (                ),
    .SDRAM_DQML          (                ),
    .SDRAM_DQMH          (                ),
    .SDRAM_nWE           (                ),
    .SDRAM_nCAS          (                ),
    .SDRAM_nRAS          (                ),
    .SDRAM_nCS           (                ),
    .SDRAM_BA            (                )
);

assign HDMI_PCLK = clk_sys;

wire [15:0] dac_l_in = {~audio_l[15], audio_l[14:0]};
wire [15:0] dac_r_in = {~audio_r[15], audio_r[14:0]};

dac #(.C_bits(16)) dac_l (
    .clk_i   ( clk_audio ),
    .res_n_i ( 1'b1      ),
    .dac_i   ( dac_l_in  ),
    .dac_o   ( AUDIO_L   )
);

dac #(.C_bits(16)) dac_r (
    .clk_i   ( clk_audio ),
    .res_n_i ( 1'b1      ),
    .dac_i   ( dac_r_in  ),
    .dac_o   ( AUDIO_R   )
);

i2s i2s (
    .reset      ( 1'b0           ),
    .clk        ( clk_audio      ),
    .clk_rate   ( 32'd24_576_923 ),
    .sclk       ( I2S_BCK        ),
    .lrclk      ( I2S_LRCK       ),
    .sdata      ( I2S_DATA       ),
    .left_chan  ( audio_l        ),
    .right_chan ( audio_r        )
);

assign HDMI_MCLK  = 1'b0;
assign HDMI_BCK   = I2S_BCK;
assign HDMI_LRCK  = I2S_LRCK;
assign HDMI_SDATA = I2S_DATA;

endmodule
