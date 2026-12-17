module fpu_port (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        req,
    input  logic        rw,
    input  logic [4:0]  cir,
    input  logic [31:0] wdata,
    output logic        ack,
    output logic [31:0] rdata
);
  logic        strobe_n;
  logic        rw_q;
  logic [4:0]  cir_q;
  logic [31:0] wdata_q;
  logic [31:0] d_o;
  logic [3:0]  d_oe;
  logic [1:0]  dsack_n;
  logic        dsack_oe;
  typedef enum logic [1:0] {IDLE, BUS, DONE} st_t;
  st_t st;
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      st <= IDLE; strobe_n <= 1'b1; ack <= 1'b0; rdata <= '0; rw_q <= 1'b1; cir_q <= '0; wdata_q <= '0;
    end else begin
      case (st)
        IDLE: if (req) begin strobe_n <= 1'b0; rw_q <= rw; cir_q <= cir; wdata_q <= wdata; st <= BUS; end
        BUS:  if (dsack_oe && dsack_n != 2'b11) begin
                rdata <= d_o; strobe_n <= 1'b1; ack <= 1'b1; st <= DONE;
              end
        DONE: if (!req) begin ack <= 1'b0; st <= IDLE; end
        default: st <= IDLE;
      endcase
    end
  end
  rd68884_top #(.BUS_SYNC(1), .BUS_SYNC_WAIT(1)) fpu (
      .clk(clk), .rst_n(rst_n), .reset_n_i(rst_n),
      .cs_n_i(strobe_n), .as_n_i(strobe_n), .ds_n_i(strobe_n), .rw_i(rw_q),
      .size_n_i(1'b1), .a_i({cir_q[4:1], 1'b1}),
      .d_i(wdata_q), .d_o(d_o), .d_oe(d_oe), .dsack_n_o(dsack_n), .dsack_oe(dsack_oe));
endmodule
