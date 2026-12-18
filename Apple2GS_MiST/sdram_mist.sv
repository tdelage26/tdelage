//
// Copyright (c) 2018 Sorgelig (base structure); accelerator changes for the Apple IIgs core.
// GPLv3, as rtl/sdram.sv.
//
module sdram_mist #(
    parameter [4:0] RASCAS_DELAY = 5'd3,
    parameter [4:0] CAS_LATENCY  = 5'd3
)(
    inout      [15:0] SDRAM_DQ,
    output reg [12:0] SDRAM_A,
    output            SDRAM_DQML,
    output            SDRAM_DQMH,
    output reg [1:0]  SDRAM_BA,
    output            SDRAM_nCS,
    output reg        SDRAM_nWE,
    output reg        SDRAM_nRAS,
    output reg        SDRAM_nCAS,
    output            SDRAM_CLK,
    output            SDRAM_CKE,

    input             init,
    input             clk,

    input             ph_tgl,
    input             ph0_tgl,
    input             cyc_long,
    input             gate_off,

    // ch0: single-word write
    input      [24:1] addr0, input wrl0, input wrh0, input [15:0] din0,
    input             req0, output reg ack0,
    // ch1: burst-8 read -> 128-bit line
    input      [24:1] addr1,
    output    [127:0] dout1, input req1, output reg ack1,
    // ch2: single-word write (upload)
    input      [24:1] addr2, input wrl2, input wrh2, input [15:0] din2,
    input             req2, output reg ack2,
    // ch3: single-word read (native-speed CPU reads, early ack)
    input      [24:1] addr3,
    output     [15:0] dout3, input req3, output reg ack3,
    input      [24:1] addr4, input we4, input wrl4, input wrh4, input [15:0] din4,
    input             req4, output reg ack4,
    output reg        beat4,
    output reg  [2:0] beat4_idx,
    output reg [15:0] beat4_data
);
    assign SDRAM_nCS  = 0;
    assign SDRAM_CKE  = 1;
    assign {SDRAM_DQMH,SDRAM_DQML} = SDRAM_A[12:11];

    reg [15:0] dq_out; reg dq_oe;
    assign SDRAM_DQ = dq_oe ? dq_out : 16'bzzzz_zzzz_zzzz_zzzz;

    initial begin ack0 = 0; ack1 = 0; ack2 = 0; ack3 = 0; ack4 = 0; end

    reg [127:0] line;
    reg [15:0]  word3;
    reg [15:0]  dq_in;
    assign dout1 = line;
    assign dout3 = word3;

    localparam BURST_CODE     = 3'b011;       // burst length 8 (reads)
    localparam NO_WRITE_BURST = 1'b1;         // single-location writes
    localparam [12:0] MODE = {3'b000, NO_WRITE_BURST, 2'b00, CAS_LATENCY[2:0], 1'b0, BURST_CODE};

    function automatic [1:0]  a_bank(input [24:1] a); a_bank = a[24:23]; endfunction
    function automatic [12:0] a_row (input [24:1] a); a_row  = a[22:10]; endfunction
    function automatic [8:0]  a_col (input [24:1] a); a_col  = a[9:1];   endfunction

    localparam [4:0] STATE_IDLE  = 5'd0;
    localparam [4:0] STATE_START = 5'd1;
    localparam [4:0] STATE_CONT  = STATE_START + RASCAS_DELAY;       // 4
    localparam [4:0] STATE_RDAT0 = STATE_CONT + CAS_LATENCY + 5'd1;  // 8
    localparam [4:0] STATE_RDATL = STATE_RDAT0 + 5'd7;               // 15
    localparam [4:0] STATE_LDAT0 = STATE_RDAT0 + 5'd1;               // 9
    localparam [4:0] STATE_LDATL = STATE_RDATL + 5'd1;               // 16
    localparam [4:0] STATE_LAST_RD = STATE_RDATL + 5'd3;             // 18
    localparam [4:0] STATE_LAST_WR = STATE_CONT  + 5'd4;             // 8

    localparam [7:0] LEN_RD = 8'd19;
    localparam [7:0] LEN_WR = 8'd9;

    localparam CMD_NOP=3'b111, CMD_ACTIVE=3'b011, CMD_READ=3'b101, CMD_WRITE=3'b100,
               CMD_PRECHARGE=3'b010, CMD_AUTO_REFRESH=3'b001, CMD_LOAD_MODE=3'b000;
    localparam MODE_NORMAL=2'b00, MODE_RESET=2'b01, MODE_LDM=2'b10, MODE_PRE=2'b11;

    reg  [4:0] state = STATE_IDLE;
    reg        active = 0, we = 0, is_read = 0;
    reg  [2:0] serving = 3'd0;
    reg [24:1] cur = 0;
    reg [15:0] wdata = 0;
    reg  [1:0] wdqm = 0;

    reg [9:0] rfs_cnt = 0; reg rfs = 0; reg rfs_set = 0;
    always @(posedge clk) begin
        rfs_set <= 0;
        rfs_cnt <= rfs_cnt + 1'd1;
        if (rfs_cnt == 10'd850) begin rfs_set <= 1; rfs_cnt <= 0; end
    end

    reg       ph_s = 1'b0;
    reg [7:0] t_cnt = 8'hff;
    reg       gate_off_s = 1'b1;
    wire      ph_edge = ph_tgl != ph_s;
    wire [7:0] t_eff = ph_edge ? 8'd1 : t_cnt;
    reg       p0_s = 1'b0;
    reg [7:0] u_cnt = 8'hff;
    wire [7:0] u_eff = (ph0_tgl != p0_s) ? 8'd1 : u_cnt;
    always @(posedge clk) begin
        ph_s <= ph_tgl;
        p0_s <= ph0_tgl;
        gate_off_s <= gate_off;
        t_cnt <= t_nx;
        u_cnt <= u_nx;
    end
    wire [7:0] t_nx = (t_eff == 8'hff) ? 8'hff : t_eff + 8'd1;
    wire [7:0] u_nx = (u_eff == 8'hff) ? 8'hff : u_eff + 8'd1;
    wire       known_nx = t_nx >= 8'd9;
    wire [8:0] t_rd = {1'b0, t_nx} + LEN_RD;
    wire [8:0] t_wr = {1'b0, t_nx} + LEN_WR;
    wire [8:0] u_rd = {1'b0, u_nx} + LEN_RD;
    wire [8:0] u_wr = {1'b0, u_nx} + LEN_WR;
    reg ok_rd_f = 1'b0, ok_wr_f = 1'b0, ok_rd_s = 1'b0, ok_wr_s = 1'b0;
    always @(posedge clk) begin
        ok_rd_f <= gate_off_s | ((known_nx | t_rd <= 9'd20) & t_rd <= 9'd51);
        ok_wr_f <= gate_off_s | ((known_nx | t_wr <= 9'd20) & t_wr <= 9'd51);
        ok_rd_s <= known_nx & (t_rd <= 9'd123 | u_rd <= 9'd123);
        ok_wr_s <= known_nx & (t_wr <= 9'd123 | u_wr <= 9'd123);
    end
    reg known_q = 1'b0;
    always @(posedge clk) known_q <= known_nx;
    wire p0_edge = ph0_tgl != p0_s;
    wire ok_rd = ph_edge | ok_rd_f | (cyc_long & (ok_rd_s | (p0_edge & known_q)));
    wire ok_wr = ph_edge | ok_wr_f | (cyc_long & (ok_wr_s | (p0_edge & known_q)));

    reg [1:0] mode = MODE_RESET;
    reg [4:0] rst = 5'h1f;
    reg       init_old = 0;
    wire [4:0] state_last = (mode != MODE_NORMAL) ? STATE_LAST_WR
                          : is_read ? STATE_LAST_RD : STATE_LAST_WR;
    always @(posedge clk) begin
        init_old <= init;
        if (init_old & ~init) rst <= 5'h1f;
        else if (state == state_last) begin
            if (rst != 0) begin
                rst <= rst - 5'd1;
                if      (rst == 5'd14) mode <= MODE_PRE;
                else if (rst == 5'd3)  mode <= MODE_LDM;
                else                   mode <= MODE_RESET;
            end else mode <= MODE_NORMAL;
        end
    end

    always @(posedge clk) begin
        beat4 <= 1'b0;

        if (state == STATE_IDLE && mode == MODE_NORMAL) begin
            if (ack0 != req0) begin
                cur <= addr0; wdata <= din0; wdqm <= ~{wrh0,wrl0};
                active <= 1; we <= 1; is_read <= 0; serving <= 3'd0; state <= STATE_START;
            end else if (ack3 != req3) begin
                cur <= addr3; wdqm <= 2'b00;
                active <= 1; we <= 0; is_read <= 1; serving <= 3'd3; state <= STATE_START;
            end else if (ack2 != req2 && ok_wr) begin
                cur <= addr2; wdata <= din2; wdqm <= ~{wrh2,wrl2};
                active <= 1; we <= 1; is_read <= 0; serving <= 3'd2; state <= STATE_START;
            end else if (ack4 != req4 && (we4 ? ok_wr : ok_rd)) begin
                cur <= addr4; wdata <= din4; wdqm <= we4 ? ~{wrh4,wrl4} : 2'b00;
                active <= 1; we <= we4; is_read <= ~we4; serving <= 3'd4; state <= STATE_START;
            end else if (ack1 != req1 && ok_rd) begin
                cur <= addr1; wdqm <= 2'b00;
                active <= 1; we <= 0; is_read <= 1; serving <= 3'd1; state <= STATE_START;
            end else if (rfs && ok_wr) begin
                rfs <= 0; active <= 0; we <= 0; is_read <= 0; state <= STATE_START;
            end
        end

        if (rfs_set) rfs <= 1;

        dq_in <= SDRAM_DQ;
        if (mode == MODE_NORMAL && is_read && serving == 3'd1
            && state >= STATE_LDAT0 && state <= STATE_LDATL)
            line[ {(state - STATE_LDAT0), 4'b0} +: 16 ] <= dq_in;

        if (mode == MODE_NORMAL && is_read && serving == 3'd4
            && state >= STATE_LDAT0 && state <= STATE_LDATL) begin
            beat4 <= 1'b1;
            beat4_idx <= state[2:0] - STATE_LDAT0[2:0];
            beat4_data <= dq_in;
        end

        if (mode == MODE_NORMAL && is_read && serving == 3'd3 && state == STATE_LDAT0) begin
            word3 <= dq_in;
            ack3  <= req3;
        end

        if (mode == MODE_NORMAL && active) begin
            if (is_read && serving == 3'd1 && state == STATE_LDATL) ack1 <= req1;
            if (is_read && serving == 3'd4 && state == STATE_LDATL) ack4 <= req4;
            if (we && state == STATE_CONT) begin
                if (serving == 3'd0)      ack0 <= req0;
                else if (serving == 3'd4) ack4 <= req4;
                else                      ack2 <= req2;
            end
        end

        if (mode != MODE_NORMAL || state != STATE_IDLE) begin
            state <= state + 5'd1;
            if (state == state_last) begin state <= STATE_IDLE; active <= 0; end
        end
    end

    wire [8:0] cur_col = a_col(cur);
    always @(posedge clk) begin
        if (state == STATE_START) SDRAM_BA <= (mode == MODE_NORMAL) ? a_bank(cur) : 2'b00;

        dq_oe <= 1'b0;
        casex ({active, we, mode, state})
            {2'bXX, MODE_NORMAL, STATE_START}: {SDRAM_nRAS,SDRAM_nCAS,SDRAM_nWE} <= active ? CMD_ACTIVE : CMD_AUTO_REFRESH;
            {2'b11, MODE_NORMAL, STATE_CONT }: begin {SDRAM_nRAS,SDRAM_nCAS,SDRAM_nWE} <= CMD_WRITE; dq_out <= wdata; dq_oe <= 1'b1; end
            {2'b10, MODE_NORMAL, STATE_CONT }: {SDRAM_nRAS,SDRAM_nCAS,SDRAM_nWE} <= CMD_READ;
            {2'bXX, MODE_LDM,    STATE_START}: {SDRAM_nRAS,SDRAM_nCAS,SDRAM_nWE} <= CMD_LOAD_MODE;
            {2'bXX, MODE_PRE,    STATE_START}: {SDRAM_nRAS,SDRAM_nCAS,SDRAM_nWE} <= CMD_PRECHARGE;
            default:                            {SDRAM_nRAS,SDRAM_nCAS,SDRAM_nWE} <= CMD_NOP;
        endcase

        if (mode == MODE_NORMAL) begin
            casex (state)
                STATE_START: SDRAM_A <= a_row(cur);
                STATE_CONT:  SDRAM_A <= we              ? {wdqm, 2'b10, cur_col} :
                                        serving == 3'd3 ? {2'b00, 2'b10, cur_col}
                                                        : {2'b00, 2'b10, cur_col[8:3], 3'b000};
                default: ;
            endcase
        end
        else if (mode == MODE_LDM && state == STATE_START) SDRAM_A <= MODE;
        else if (mode == MODE_PRE && state == STATE_START) SDRAM_A <= 13'b0010000000000;
        else SDRAM_A <= 0;
    end

`ifdef SIDI
    localparam FAMILY = "Cyclone IV E";
`else
    localparam FAMILY = "Cyclone III";
`endif

    altddio_out #(
        .extend_oe_disable("OFF"), .intended_device_family(FAMILY), .invert_output("OFF"),
        .lpm_hint("UNUSED"), .lpm_type("altddio_out"), .oe_reg("UNREGISTERED"),
        .power_up_high("OFF"), .width(1)
    ) sdramclk_ddr (
        .datain_h(1'b0), .datain_l(1'b1), .outclock(clk), .dataout(SDRAM_CLK),
        .aclr(1'b0), .aset(1'b0), .oe(1'b1), .outclocken(1'b1), .sclr(1'b0), .sset(1'b0)
    );
endmodule
