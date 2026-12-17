module tg68k_fpu (
    input  wire        clk,
    input  wire        clk_fpu,
    input  wire        rst_n,
    input  wire        run,
    input  wire [15:0] opcode,
    input  wire [15:0] cmd,
    input  wire [31:0] ea,
    input  wire [31:0] pc,
    input  wire [31:0] spc,
    input  wire        step,
    input  wire [15:0] bus_din,
    output wire        done,
    output wire        idle,
    output wire        trap,
    output wire [7:0]  vec,
    output wire [1:0]  fmt,
    output wire        jump,
    output wire [31:0] npc,
    output wire        bus_own,
    output wire [31:0] bus_addr,
    output wire [1:0]  bus_state,
    output wire        bus_uds_n,
    output wire        bus_lds_n,
    output wire [15:0] bus_wdata,
    output wire [3:0]  rn,
    input  wire [31:0] rq,
    output wire        rwe,
    output wire [31:0] rd
);
  wire        req, rw, ack, ack_s;
  wire [4:0]  cir;
  wire [31:0] cw, cr;
  tg68k_fpu_engine engine (
      .clk(clk), .rst_n(rst_n), .run(run), .opcode(opcode), .cmd(cmd), .ea(ea), .pc(pc), .spc(spc),
      .step(step), .bus_din(bus_din), .done(done), .idle(idle), .trap(trap), .vec(vec), .fmt(fmt), .jump(jump), .npc(npc),
      .bus(bus_own), .bus_addr(bus_addr), .bus_state(bus_state), .bus_uds_n(bus_uds_n), .bus_lds_n(bus_lds_n),
      .bus_wdata(bus_wdata), .rn(rn), .rq(rq), .rwe(rwe), .rd(rd),
      .cp_req(req), .cp_rw(rw), .cp_cir(cir), .cp_wdata(cw), .cp_ack(ack_s), .cp_rdata(cr));
  fpu_port port (
      .clk(clk_fpu), .rst_n(rst_n), .req(req), .rw(rw), .cir(cir), .wdata(cw), .ack(ack), .rdata(cr));
  tg68k_fpu_sync acksync (.clk(clk), .rst_n(rst_n), .d(ack), .q(ack_s));
endmodule

module tg68k_fpu_sync (
    input  wire clk,
    input  wire rst_n,
    input  wire d,
    output wire q
);
  reg [3:0] s;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) s <= 4'b0; else s <= {s[2:0], d};
  assign q = s[3];
endmodule
