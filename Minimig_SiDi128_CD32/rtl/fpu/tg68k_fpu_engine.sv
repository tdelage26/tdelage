module tg68k_fpu_engine (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        run,
    input  logic [15:0] opcode,
    input  logic [15:0] cmd,
    input  logic [31:0] ea,
    input  logic [31:0] pc,
    input  logic [31:0] spc,
    input  logic        step,
    input  logic [15:0] bus_din,
    output logic        done,
    output logic        idle,
    output logic        trap,
    output logic [7:0]  vec,
    output logic [1:0]  fmt,
    output logic        jump,
    output logic [31:0] npc,
    output logic        bus,
    output logic [31:0] bus_addr,
    output logic [1:0]  bus_state,
    output logic        bus_uds_n,
    output logic        bus_lds_n,
    output logic [15:0] bus_wdata,
    output logic [3:0]  rn,
    input  logic [31:0] rq,
    output logic        rwe,
    output logic [31:0] rd,
    output logic        cp_req,
    output logic        cp_rw,
    output logic [4:0]  cp_cir,
    output logic [31:0] cp_wdata,
    input  logic        cp_ack,
    input  logic [31:0] cp_rdata
);
  localparam logic [4:0] CIR_RESPONSE = 5'h00, CIR_CONTROL = 5'h02, CIR_COMMAND = 5'h0A, CIR_CONDITION = 5'h0E,
                         CIR_SAVE = 5'h04, CIR_RESTORE = 5'h06, CIR_OPERAND = 5'h10, CIR_REGSEL = 5'h14, CIR_INSTADDR = 5'h18;

  typedef enum logic [5:0] {
    S_IDLE, S_GOT, S_RESP, S_DISP, S_AFTER,
    S_XSETUP, S_XSETUP2, S_XREG, S_XREG2, S_XLONG, S_XLONG2, S_XEND,
    S_SREG, S_MULT, S_MULT2, S_MULT3,
    S_SV, S_SV1, S_SV2, S_SV3, S_SV4, S_RS, S_RS1, S_RS2, S_RS3, S_RS4, S_RS5, S_RS6,
    S_COND, S_BR, S_BR2, S_DB, S_DB2, S_DB3, S_SCC,
    S_EXC, S_ABORT, S_FIN, S_NPC, S_NPC2, S_KILL, S_KILL2,
    S_CIR, S_CIR2, S_MEM, S_MEM2
  } st_t;
  st_t st, ret;

  logic [15:0] prim;
  logic [31:0] addr;
  logic [7:0]  left;
  logic [31:0] w;
  logic [7:0]  mask;
  logic [7:0]  len;
  logic [2:0]  m_n, x_n;
  logic [31:0] m_a, m_v;
  logic        m_wr;
  logic        cond;
  logic        tf;
  logic        scc;
  logic [3:0]  imm_used;
  logic [7:0]  avec;
  logic [31:0] nxt;
  always_comb begin
    if (is_bcc)                                  nxt = pc + (opcode[6] ? 32'd6 : 32'd4);
    else if (opcode[8])                          nxt = pc + 32'd2;
    else if (is_cnd && mode == 3'b001)           nxt = pc + 32'd6;
    else if (is_cnd && mode == 3'b111 && reg3[2:1] != 2'b00)
                                                 nxt = pc + (reg3 == 3'b010 ? 32'd6 : reg3 == 3'b011 ? 32'd8 : 32'd4);
    else unique case (mode)
      3'b101, 3'b110:                            nxt = pc + 32'd6;
      3'b111: unique case (reg3)
        3'b000, 3'b010, 3'b011:                  nxt = pc + 32'd6;
        3'b001:                                  nxt = pc + 32'd8;
        default:                                 nxt = ipc + {28'h0, imm_used};
      endcase
      default:                                   nxt = pc + 32'd4;
    endcase
  end
  wire has_idx = !is_bcc && !opcode[8] && !(is_cnd && (mode == 3'b001 || (mode == 3'b111 && reg3[2:1] != 2'b00))) &&
                 (mode == 3'b110 || (mode == 3'b111 && reg3 == 3'b011));

  wire [2:0] mode = opcode[5:3];
  wire [2:0] reg3 = opcode[2:0];
  wire       ca   = prim[15];
  wire       dr   = prim[13] | scc;
  wire       is_imm = (mode == 3'b111) && (reg3 == 3'b100);
  wire [31:0] ipc = pc + 32'd4;
  wire       is_bcc = opcode[7];
  wire       is_cnd = (opcode[8:6] == 3'b001);
  wire [31:0] ea_adj = (mode == 3'b111 && reg3[2:1] == 2'b01) && !opcode[8] ? ea + 32'd2 : ea;

  assign bus = (st != S_IDLE) && !done;
  assign idle = (st == S_IDLE);
  assign vec = prim[7:0];
  wire [31:0] disp16 = {{16{m_v[15]}}, m_v[15:0]};

  function automatic [3:0] ones(input [7:0] m);
    ones = {3'b0, m[0]} + {3'b0, m[1]} + {3'b0, m[2]} + {3'b0, m[3]} + {3'b0, m[4]} + {3'b0, m[5]} + {3'b0, m[6]} + {3'b0, m[7]};
  endfunction

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      st <= S_IDLE; ret <= S_IDLE; done <= 1'b0; trap <= 1'b0; cp_req <= 1'b0; rwe <= 1'b0;
      bus_state <= 2'b01; bus_uds_n <= 1'b1; bus_lds_n <= 1'b1; bus_addr <= '0; bus_wdata <= '0;
      prim <= '0; addr <= '0; left <= '0; w <= '0; mask <= '0; len <= '0; m_n <= '0; x_n <= '0; m_a <= '0; m_v <= '0; m_wr <= 1'b0;
      cp_rw <= 1'b1; cp_cir <= '0; cp_wdata <= '0; rn <= '0; rd <= '0;
      jump <= 1'b0; npc <= '0; cond <= 1'b0; tf <= 1'b0; scc <= 1'b0; imm_used <= '0; fmt <= 2'b00; avec <= 8'd11;
    end else if (step) begin
      rwe <= 1'b0;
      if (!run && st != S_IDLE && st != S_FIN && st != S_CIR && st != S_CIR2 && st != S_KILL && st != S_KILL2) begin
        st <= S_KILL;
        bus_state <= 2'b01; bus_uds_n <= 1'b1; bus_lds_n <= 1'b1;
      end else
      case (st)
        S_IDLE: begin
          done <= 1'b0; trap <= 1'b0; mask <= 8'h0; jump <= 1'b0; scc <= 1'b0; imm_used <= 4'd0; fmt <= 2'b00; avec <= 8'd11;
          rn <= {1'b1, reg3};
          if (run && !done && opcode[8:6] == 3'b100) st <= S_SV;
          else if (run && !done && opcode[8:6] == 3'b101) st <= S_RS;
          else if (run && !done) begin
            cp_rw <= 1'b0; st <= S_CIR; ret <= S_RESP;
            if (is_bcc)      begin cond <= 1'b1; cp_cir <= CIR_CONDITION; cp_wdata <= {10'h0, opcode[5:0], 16'h0}; end
            else if (is_cnd) begin cond <= 1'b1; cp_cir <= CIR_CONDITION; cp_wdata <= {10'h0, cmd[5:0], 16'h0}; end
            else             begin cond <= 1'b0; cp_cir <= CIR_COMMAND;   cp_wdata <= {cmd, 16'h0}; end
          end
        end
        S_RESP: begin cp_cir <= CIR_RESPONSE; cp_rw <= 1'b1; st <= S_CIR; ret <= S_GOT; end
        S_GOT:  begin prim <= cp_rdata[31:16]; st <= S_DISP; end
        S_DISP: begin
`ifdef ENG_TRACE
          $display("  eng: op %04x cmd %04x prim %04x pc %08x spc %08x ea %08x", opcode, cmd, prim, pc, spc, ea);
`endif
          if (prim[14]) begin
            prim[14] <= 1'b0;
            cp_cir <= CIR_INSTADDR; cp_rw <= 1'b0; cp_wdata <= pc; st <= S_CIR; ret <= S_DISP;
          end else if (prim[13:9] == 5'b01110 && !ca) begin
            cp_cir <= CIR_CONTROL; cp_rw <= 1'b0; cp_wdata <= 32'h0002_0000; st <= S_CIR;
            ret <= (prim[9:8] == 2'b00) ? S_EXC : S_NPC;
            fmt <= (prim[9:8] == 2'b01) ? 2'b11 : (prim[9:8] == 2'b10) ? 2'b10 : 2'b00;
          end else if (prim[12:9] == 4'b0100) begin
            tf <= prim[0];
            st <= ca ? S_RESP : cond ? S_COND : S_FIN;
          end else if (prim[12:11] == 2'b10) begin
            len <= prim[7:0]; left <= prim[7:0]; st <= S_XSETUP;
          end else if (prim[12:8] == 5'h0C) begin
            rn <= prim[3:0]; st <= S_SREG;
          end else if (prim[12:8] == 5'h01) begin
            len <= prim[7:0];
            cp_cir <= CIR_REGSEL; cp_rw <= 1'b1; st <= S_CIR; ret <= S_MULT;
          end else begin
            st <= S_ABORT;
          end
        end
        S_AFTER: begin
          if (is_imm && !cond && !dr && prim[12:11] == 2'b10) imm_used <= imm_used + ((len == 8'd1) ? 4'd2 : len[3:0]);
          st <= scc ? S_FIN : ca ? S_RESP : S_FIN;
        end

        S_SV:  begin cp_cir <= CIR_SAVE; cp_rw <= 1'b1; st <= S_CIR; ret <= S_SV1; end
        S_SV1: begin
          if (cp_rdata[31:24] == 8'h01) st <= S_SV;
          else if (cp_rdata[31:24] == 8'h02) begin avec <= 8'd14; st <= S_ABORT; end
          else begin
            w <= {cp_rdata[31:16], 16'h0};
            left <= (cp_rdata[31:24] == 8'h00) ? 8'd0 : cp_rdata[23:16];
            if (mode == 3'b100) begin
              addr <= rq - 32'd4 - ((cp_rdata[31:24] == 8'h00) ? 32'd0 : {24'h0, cp_rdata[23:16]});
              rd   <= rq - 32'd4 - ((cp_rdata[31:24] == 8'h00) ? 32'd0 : {24'h0, cp_rdata[23:16]}); rwe <= 1'b1;
            end else addr <= (mode == 3'b010) ? rq : ea_adj;
            st <= S_SV2;
          end
        end
        S_SV2: begin m_a <= addr; m_n <= 3'd4; m_v <= w; m_wr <= 1'b1; st <= S_MEM; ret <= S_SV3; end
        S_SV3: if (left == 8'd0) st <= S_FIN; else begin cp_cir <= CIR_OPERAND; cp_rw <= 1'b1; st <= S_CIR; ret <= S_SV4; end
        S_SV4: begin m_a <= addr + {24'h0, left}; m_n <= 3'd4; m_v <= cp_rdata; m_wr <= 1'b1; left <= left - 8'd4; st <= S_MEM; ret <= S_SV3; end

        S_RS:  begin addr <= (mode == 3'b010 || mode == 3'b011) ? rq : ea_adj; st <= S_RS1; end
        S_RS1: begin m_a <= addr; m_n <= 3'd4; m_wr <= 1'b0; st <= S_MEM; ret <= S_RS2; end
        S_RS2: begin w <= m_v; cp_cir <= CIR_RESTORE; cp_rw <= 1'b0; cp_wdata <= {m_v[31:16], 16'h0}; st <= S_CIR; ret <= S_RS3; end
        S_RS3: begin cp_cir <= CIR_RESTORE; cp_rw <= 1'b1; st <= S_CIR; ret <= S_RS4; end
        S_RS4: begin
          if (cp_rdata[31:24] == 8'h02) begin avec <= 8'd14; st <= S_ABORT; end
          else begin left <= (w[31:24] == 8'h00) ? 8'd0 : w[23:16]; len <= 8'd4; st <= S_RS5; end
        end
        S_RS5: begin
          if (left == 8'd0) begin
            if (mode == 3'b011) begin rd <= rq + 32'd4 + ((w[31:24] == 8'h00) ? 32'd0 : {24'h0, w[23:16]}); rwe <= 1'b1; end
            st <= S_FIN;
          end else begin m_a <= addr + {24'h0, len}; m_n <= 3'd4; m_wr <= 1'b0; st <= S_MEM; ret <= S_RS6; end
        end
        S_RS6: begin cp_cir <= CIR_OPERAND; cp_rw <= 1'b0; cp_wdata <= m_v; len <= len + 8'd4; left <= left - 8'd4; st <= S_CIR; ret <= S_RS5; end

        S_COND: begin
          if (is_bcc) begin
            m_a <= pc + 32'd2; m_n <= opcode[6] ? 3'd4 : 3'd2; m_wr <= 1'b0; st <= S_MEM; ret <= S_BR;
          end else if (mode == 3'b001) begin
            rn <= {1'b0, reg3}; st <= S_DB;
          end else if (mode == 3'b111 && reg3[2:1] != 2'b00) begin
            npc <= pc + (reg3 == 3'b010 ? 32'd6 : reg3 == 3'b011 ? 32'd8 : 32'd4); jump <= 1'b1;
            if (tf) begin prim[7:0] <= 8'd7; fmt <= 2'b10; st <= S_EXC; end else st <= S_FIN;
          end else begin
            scc <= 1'b1; len <= 8'd1; left <= 8'd1; st <= S_XSETUP;
          end
        end
        S_BR: begin
          npc  <= pc + 32'd2 + (tf ? (opcode[6] ? m_v : disp16) : (opcode[6] ? 32'd4 : 32'd2));
          jump <= 1'b1; st <= S_FIN;
        end
        S_DB: begin
          if (tf) begin npc <= pc + 32'd6; jump <= 1'b1; st <= S_FIN; end
          else begin rd <= {rq[31:16], rq[15:0] - 16'd1}; rwe <= 1'b1; w <= rq; st <= S_DB2; end
        end
        S_DB2: begin
          if (w[15:0] == 16'h0) begin npc <= pc + 32'd6; jump <= 1'b1; st <= S_FIN; end
          else begin m_a <= pc + 32'd4; m_n <= 3'd2; m_wr <= 1'b0; st <= S_MEM; ret <= S_DB3; end
        end
        S_DB3: begin npc <= pc + 32'd4 + disp16; jump <= 1'b1; st <= S_FIN; end

        S_XSETUP: begin
          rn <= (mode[2:1] == 2'b00) ? {mode[0], reg3} : {1'b1, reg3};
          st <= S_XSETUP2;
        end
        S_XSETUP2: begin
          unique case (mode)
            3'b000, 3'b001: st <= S_XREG;
            3'b010: begin addr <= rq; st <= S_XLONG; end
            3'b011: begin addr <= rq; rd <= rq + ((len == 8'd1 && reg3 == 3'd7) ? 32'd2 : {24'h0, len}); rwe <= 1'b1; st <= S_XLONG; end
            3'b100: begin
              addr <= rq - ((len == 8'd1 && reg3 == 3'd7) ? 32'd2 : {24'h0, len});
              rd   <= rq - ((len == 8'd1 && reg3 == 3'd7) ? 32'd2 : {24'h0, len}); rwe <= 1'b1; st <= S_XLONG;
            end
            default: begin
              addr <= is_imm ? ipc + {28'h0, imm_used} + (len == 8'd1 ? 32'd1 : 32'd0) : ea_adj;
              st <= S_XLONG;
            end
          endcase
        end
        S_XREG: begin
          if (!dr) begin
            cp_cir <= CIR_OPERAND; cp_rw <= 1'b0;
            cp_wdata <= (len == 8'd1) ? {rq[7:0], 24'h0} : (len == 8'd2) ? {rq[15:0], 16'h0} : rq;
            st <= S_CIR; ret <= S_AFTER;
          end else if (scc) begin
            rd <= {rq[31:8], {8{tf}}}; rwe <= 1'b1; st <= S_AFTER;
          end else begin
            cp_cir <= CIR_OPERAND; cp_rw <= 1'b1; st <= S_CIR; ret <= S_XREG2;
          end
        end
        S_XREG2: begin
          rd <= (len == 8'd1) ? {rq[31:8], cp_rdata[31:24]} : (len == 8'd2) ? {rq[31:16], cp_rdata[31:16]} : cp_rdata;
          rwe <= 1'b1; st <= S_AFTER;
        end
        S_XLONG: begin
          m_a <= addr; m_n <= (left >= 8'd4) ? 3'd4 : left[2:0]; x_n <= (left >= 8'd4) ? 3'd4 : left[2:0];
          if (scc) begin m_v <= {32{tf}}; m_wr <= 1'b1; st <= S_MEM; ret <= S_XEND; end
          else if (!dr) begin m_wr <= 1'b0; st <= S_MEM; ret <= S_XLONG2; end
          else begin cp_cir <= CIR_OPERAND; cp_rw <= 1'b1; st <= S_CIR; ret <= S_XLONG2; end
        end
        S_XLONG2: begin
          if (!dr) begin
            cp_cir <= CIR_OPERAND; cp_rw <= 1'b0;
            cp_wdata <= (x_n == 3'd1) ? {m_v[7:0], 24'h0} : (x_n == 3'd2) ? {m_v[15:0], 16'h0} : (x_n == 3'd3) ? {m_v[23:0], 8'h0} : m_v;
            st <= S_CIR; ret <= S_XEND;
          end else begin
            m_v <= (x_n == 3'd1) ? {24'h0, cp_rdata[31:24]} : (x_n == 3'd2) ? {16'h0, cp_rdata[31:16]} : (x_n == 3'd3) ? {8'h0, cp_rdata[31:8]} : cp_rdata;
            m_n <= x_n;
            m_wr <= 1'b1; st <= S_MEM; ret <= S_XEND;
          end
        end
        S_XEND: begin
          addr <= addr + {29'h0, x_n}; left <= left - {5'h0, x_n};
          if (left == {5'h0, x_n}) st <= (mask != 8'h0) ? S_MULT2 : S_AFTER;
          else st <= S_XLONG;
        end

        S_SREG: begin cp_cir <= CIR_OPERAND; cp_rw <= 1'b0; cp_wdata <= rq; st <= S_CIR; ret <= S_AFTER; end

        S_MULT: begin
          mask <= cp_rdata[31:24]; rn <= {1'b1, reg3};
          st <= (cp_rdata[31:24] == 8'h0) ? S_AFTER : S_MULT3;
        end
        S_MULT3: begin
          unique case (mode)
            3'b100: begin addr <= rq - {24'h0, len}; end
            3'b010, 3'b011: addr <= rq;
            default: addr <= ea_adj;
          endcase
          if (mode == 3'b011) begin rd <= rq + {24'h0, len} * {28'h0, ones(mask)}; rwe <= 1'b1; end
          if (mode == 3'b100) begin rd <= rq - {24'h0, len} * {28'h0, ones(mask)}; rwe <= 1'b1; end
          left <= len; st <= S_XLONG;
        end
        S_MULT2: begin
          mask <= mask & (mask - 8'd1);
          if ((mask & (mask - 8'd1)) == 8'h0) st <= S_AFTER;
          else begin
            if (mode == 3'b100) addr <= addr - {24'h0, len} - {24'h0, len};
            left <= len; st <= S_XLONG;
          end
        end

        S_EXC:   begin trap <= 1'b1; st <= S_FIN; end
        S_KILL:  begin cp_cir <= CIR_CONTROL; cp_rw <= 1'b0; cp_wdata <= 32'h0001_0000; st <= S_CIR; ret <= S_KILL2; end
        S_KILL2: begin mask <= 8'h0; st <= S_IDLE; end
        S_ABORT: begin cp_cir <= CIR_CONTROL; cp_rw <= 1'b0; cp_wdata <= 32'h0001_0000; prim[7:0] <= avec; st <= S_CIR; ret <= S_EXC; end
        S_NPC: begin
          npc <= nxt; jump <= 1'b1;
          if (has_idx) begin m_a <= pc + 32'd4; m_n <= 3'd2; m_wr <= 1'b0; st <= S_MEM; ret <= S_NPC2; end
          else st <= S_EXC;
        end
        S_NPC2: begin
          if (m_v[8]) npc <= npc + (m_v[5:4] == 2'b10 ? 32'd2 : m_v[5:4] == 2'b11 ? 32'd4 : 32'd0)
                                 + (m_v[1:0] == 2'b10 ? 32'd2 : m_v[1:0] == 2'b11 ? 32'd4 : 32'd0);
          st <= S_EXC;
        end
        S_FIN:   begin
`ifdef ENG_TRACE
          if (!done) $display("  eng: done trap=%0d", trap);
`endif
          if (!done && !jump && imm_used != 4'd0) begin npc <= ipc + {28'h0, imm_used}; jump <= 1'b1; end
          else done <= 1'b1;
          mask <= 8'h0;
          if (!run) begin st <= S_IDLE; done <= 1'b0; end
        end

        S_CIR:  begin cp_req <= 1'b1; if (cp_ack) begin cp_req <= 1'b0; st <= S_CIR2; end end
        S_CIR2: if (!cp_ack) st <= ret;

        S_MEM: begin
`ifdef ENG_TRACE
          $display("  eng: mem %s %08x n=%0d v=%08x", m_wr ? "W" : "R", m_a, m_n, m_v);
`endif
          bus_addr  <= m_a;
          bus_state <= m_wr ? 2'b11 : 2'b10;
          if (m_a[0] || m_n == 3'd1) begin
            bus_uds_n <= m_a[0]; bus_lds_n <= ~m_a[0];
            bus_wdata <= {2{m_v[8*(m_n-1) +: 8]}};
          end else begin
            bus_uds_n <= 1'b0; bus_lds_n <= 1'b0;
            bus_wdata <= m_v[8*(m_n-2) +: 16];
          end
          st <= S_MEM2;
        end
        S_MEM2: begin
          logic [2:0] took;
          took = (bus_uds_n ^ bus_lds_n) ? 3'd1 : 3'd2;
          if (!m_wr) begin
            if (took == 3'd1) m_v <= {m_v[23:0], bus_uds_n ? bus_din[7:0] : bus_din[15:8]};
            else              m_v <= {m_v[15:0], bus_din};
          end
          m_a <= m_a + {29'h0, took}; m_n <= m_n - took;
          if (m_n == took) begin
            bus_state <= 2'b01; bus_uds_n <= 1'b1; bus_lds_n <= 1'b1;
            st <= ret;
          end else begin
            bus_addr <= m_a + {29'h0, took};
            if (m_a[0] ^ took[0] || (m_n - took) == 3'd1) begin
              bus_uds_n <= (m_a[0] ^ took[0]); bus_lds_n <= ~(m_a[0] ^ took[0]);
              bus_wdata <= {2{m_v[8*(m_n-took-1) +: 8]}};
            end else begin
              bus_uds_n <= 1'b0; bus_lds_n <= 1'b0;
              bus_wdata <= m_v[8*(m_n-took-2) +: 16];
            end
          end
        end
        default: st <= S_IDLE;
      endcase
    end
  end
endmodule
