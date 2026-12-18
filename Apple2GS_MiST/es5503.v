//============================================================================
//  Ensoniq ES5503 DOC (Digital Oscillator Chip)
//
//  32-oscillator wavetable sound generator, as fitted to the Apple IIgs with
//  64K of dedicated sound RAM.
//
//  Copyright (c) Steven A. Wilson
//
//  This program is free software; you can redistribute it and/or modify it
//  under the terms of the GNU General Public License as published by the Free
//  Software Foundation; either version 3 of the License, or (at your option)
//  any later version.
//
//  This program is distributed in the hope that it will be useful, but WITHOUT
//  ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or
//  FITNESS FOR A PARTICULAR PURPOSE. See the GNU General Public License for
//  more details.
//
//  You should have received a copy of the GNU General Public License along
//  with this program. If not, see <https://www.gnu.org/licenses/>.
//============================================================================

`timescale 1ns/1ns

module es5503
   (input	      CLK_14M,
    input	      clk_7M_en,
    input	      reset,
    input	      wr,
    input	      host_en,
    input [7:0]	      reg_addr,
    input [7:0]	      reg_data_in,
    input [7:0]	      sample_data_in,
    output reg [7:0]  data_out = 8'd0,
    output reg [16:0] addr_out = 17'd0,
    output reg [15:0] sound_out = 16'd0,
    output reg [3:0]  ca = 4'd0,
    output	      irq,
    output	      osc_en
    );

   reg [4:0]	     oscs_enabled = 5'd0;

   reg [4:0]	     current_osc = 5'd0;
   reg		     refreshing = 1'b0;
   reg		     current_refresh = 1'b0;

   reg [31:0]	     irq_pending = 32'd0;
   reg [4:0]	     irq_fifo [31:0];
   reg [4:0]	     irq_head = 5'd0;
   reg [4:0]	     irq_tail = 5'd0;
   reg [4:0]	     irq_last = 5'h1f;

   reg [2:0]	     clk_phase = 3'd0;
   reg		     osc_en_d = 1'b0;

   reg [4:0]	     rst_cnt = 5'd0;
   reg		     rst_q = 1'b0;
   wire		     rst = reset | (rst_cnt != 5'd0);

   assign osc_en = (clk_phase == 3'b111) & clk_7M_en;
   assign irq = |irq_pending;

   always @(posedge CLK_14M) begin
      osc_en_d <= osc_en;
      if (clk_7M_en)
	clk_phase <= rst ? 3'b000 : clk_phase + 3'b001;
      rst_q <= rst;
      if (reset && !rst_q)
	rst_cnt <= 5'd15;
      else if (rst_cnt != 5'd0)
	rst_cnt <= rst_cnt - 5'd1;
   end

   function [15:0] mux_addr (input [23:0] acc,
			     input [7:0]  tbl_ptr,
			     input [2:0]  tbl_index,
			     input [2:0]  res_index);
      reg [7:0]				  ptr_mask;
      reg [15:0]			  acc_mask;
      reg [23:0]			  acc_shifted;
      reg [15:0]			  acc_bits;
      reg [15:0]			  ptr_bits;
      begin
	  ptr_mask = 8'hff << tbl_index;
	  acc_mask = (16'hffff >> (8 - tbl_index));
	  acc_shifted = acc >> (9 + res_index - tbl_index);
	  acc_bits = acc_shifted[15:0] & acc_mask;
	  ptr_bits = ({8'h0, tbl_ptr} & {8'h0, ptr_mask[7:0]}) << 8;

	 mux_addr = acc_bits[15:0] | ptr_bits;
      end
   endfunction

   localparam [1:0] OP_SYNC = 2'd1, OP_SWAP = 2'd2, OP_AM = 2'd3;

   function [79:0] do_op (input [79:0] w, input [1:0] t, input [7:0] d);
      begin
	 do_op = w;
	 case (t)
	   OP_SYNC: do_op[79:56] = 24'd0;
	   OP_SWAP: begin
	      do_op[8] = 1'b0;
	      do_op[31:24] = 8'h80;
	      do_op[79:56] = 24'd0;
	   end
	   OP_AM: do_op[39:32] = d;
	   default: ;
	 endcase
      end
   endfunction

   function [79:0] do_host (input [79:0] w, input [2:0] f, input [7:0] d);
      begin
	 do_host = w;
	 case (f)
	   3'd0: do_host[55:48] = d;
	   3'd1: do_host[47:40] = d;
	   3'd2: do_host[39:32] = d;
	   3'd4: do_host[23:16] = d;
	   3'd5: begin
	      do_host[15:8] = d;
	      if (w[8] && !d[0]) begin
		 do_host[79:56] = 24'd0;
		 do_host[31:24] = 8'h80;
	      end
	   end
	   3'd6: do_host[7:0] = d;
	   default: ;
	 endcase
      end
   endfunction

   (* ramstyle = "M9K, no_rw_check" *) reg [79:0] mem [0:31];
   integer k;
   initial for (k = 0; k < 32; k = k + 1) mem[k] = 80'd0;

   reg [79:0]	     W = 80'd0;
   reg		     cprev = 1'b0;
   reg [31:0]	     clr = 32'd0;

   reg [3:0]	     sq = 4'd0;
   reg		     wbw_p = 1'b0, a_p = 1'b0, b_p = 1'b0, h_p = 1'b0, wl_p = 1'b0, wf = 1'b0;
   reg [4:0]	     wbw_i, a_i, b_i, h_i;
   reg [79:0]	     wbw_d;
   reg [1:0]	     a_t, b_t;
   reg [7:0]	     a_d, b_d, h_d;
   reg [2:0]	     h_f;

   wire [4:0]	     pred = refreshing ? (current_refresh ? 5'd0 : current_osc) :
			    (current_osc == oscs_enabled) ? current_osc : current_osc + 5'd1;

   wire		     onset = rst & ~rst_q;
   wire		     onset_fast = onset && current_osc != 5'd0 && sq == 4'd0 &&
				  !(a_p | b_p | h_p | wbw_p | wl_p);

   wire		     host_wr = wr && host_en && reg_addr[7:5] != 3'd7 && reg_addr[7:5] != 3'd3;

   reg [4:0]	     rd_addr;
   always @(*) begin
      case (sq)
	4'd2: rd_addr = a_i;
	4'd4: rd_addr = b_i;
	4'd6: rd_addr = h_i;
	4'd8: rd_addr = 5'd0;
	default: rd_addr = onset_fast ? 5'd0 : osc_en ? pred : reg_addr[4:0];
      endcase
   end

   reg [79:0]	     q = 80'd0;
   reg [4:0]	     q_i = 5'd0;
   always @(posedge CLK_14M) begin
      q <= mem[rd_addr];
      q_i <= rd_addr;
   end
   wire [79:0]	     qe = {clr[q_i] ? 24'd0 : q[79:56], q[55:0]};

   wire		     pa = a_p && a_i == q_i;
   wire		     pb = b_p && b_i == q_i;
   wire		     ph = wf ? (h_p && h_i == q_i) : (host_wr && reg_addr[4:0] == q_i);
   wire [79:0]	     qa = pa ? do_op(qe, a_t, a_d) : qe;
   wire [79:0]	     qb = pb ? do_op(qa, b_t, b_d) : qa;
   wire [79:0]	     qp = ph ? (wf ? do_host(qb, h_f, h_d) : do_host(qb, reg_addr[7:5], reg_data_in)) : qb;

   wire [79:0]	     Wc = wf ? qp : W;

   wire [1:0]	     op_t = sq[2] ? b_t : a_t;
   wire [7:0]	     op_d = sq[2] ? b_d : a_d;

   reg		     we;
   reg [4:0]	     wa;
   reg [79:0]	     wd;
   always @(*) begin
      we = 1'b0;
      wa = 5'd0;
      wd = 80'd0;
      case (sq)
	4'd1: if (wbw_p) begin we = 1'b1; wa = wbw_i; wd = wbw_d; end
	4'd3: if (a_p) begin we = 1'b1; wa = a_i; wd = do_op(qe, op_t, op_d); end
	4'd5: if (b_p) begin we = 1'b1; wa = b_i; wd = do_op(qe, op_t, op_d); end
	4'd7: if (h_p) begin we = 1'b1; wa = h_i; wd = do_host(qe, h_f, h_d); end
	default: ;
      endcase
   end
   always @(posedge CLK_14M) if (we) mem[wa] <= wd;

   wire [55:0]	     rsrc = (reg_addr[4:0] == current_osc && !wl_p) ? W[55:0] : qe[55:0];

   reg [79:0]	     wn;
   reg [24:0]	     sum, flip;
   reg		     wrapped, adv;
   reg [4:0]	     nc;
   reg		     nref, ncref;

   always @(posedge CLK_14M) begin
      addr_out <= {W[6], mux_addr(W[79:56], W[23:16], W[5:3], W[2:0])};

      if (sq != 4'd0)
	sq <= (sq == 4'd9) ? 4'd0 : sq + 4'd1;
      case (sq)
	4'd1: if (wbw_p) begin wbw_p <= 1'b0; clr[wbw_i] <= 1'b0; end
	4'd3: if (a_p) begin a_p <= 1'b0; clr[a_i] <= 1'b0; end
	4'd5: if (b_p) begin b_p <= 1'b0; clr[b_i] <= 1'b0; end
	4'd7: if (h_p) begin h_p <= 1'b0; clr[h_i] <= 1'b0; end
	4'd9: if (wl_p) begin W <= qe; wl_p <= 1'b0; end
	default: ;
      endcase

      wn = Wc;
      adv = 1'b0;
      nc = current_osc;
      nref = refreshing;
      ncref = current_refresh;
      sum = 25'd0;
      flip = 25'd0;
      wrapped = 1'b0;

      if (osc_en) begin
	 if (!Wc[8] && !refreshing) begin
	    sum = Wc[79:56] + {9'b0, Wc[47:40], Wc[55:48]};
	    flip = {sum[24], sum[23:0] ^ Wc[79:56]};
	    wrapped = flip[17 + {2'b00, Wc[2:0]}];
	    wn[79:56] = sum[23:0];

	    if (wrapped || Wc[31:24] == 8'h00) begin
	       wn[8] = Wc[9] || Wc[31:24] == 8'h00;
	       if (Wc[9])
		 wn[79:56] = 24'd0;
	       if (Wc[10]) begin
		  wn[79:56] = 24'd0;
		  if (current_osc != 5'd0 && current_osc[0] == 1'b0 && !cprev) begin
		     a_p <= 1'b1; a_i <= current_osc - 5'd1; a_t <= OP_SYNC;
		  end
		  if (Wc[10:9] == 2'd3) begin
		     if (current_osc[0]) begin
			a_p <= 1'b1; a_i <= current_osc ^ 5'h01; a_t <= OP_SWAP;
		     end
		     else begin
			b_p <= 1'b1; b_i <= current_osc ^ 5'h01; b_t <= OP_SWAP;
		     end
		  end
	       end
	       if (Wc[11] && !irq_pending[current_osc]) begin
		  irq_pending[current_osc] <= 1'b1;
		  irq_fifo[irq_tail] <= current_osc;
		  irq_tail <= irq_tail + 1'd1;
	       end
	    end

	    if (Wc[10:9] == 2'd2 && current_osc[0] == 1'b1) begin
	       sound_out <= 16'h0000;
	       if (current_osc != 5'd31) begin
		  b_p <= 1'b1; b_i <= current_osc + 5'd1; b_t <= OP_AM; b_d <= Wc[31:24] ^ 8'h80;
	       end
	    end
	    else
	      sound_out <= $signed(Wc[31:24] ^ 8'h80) * $signed({8'b0, Wc[39:32]});

	    ca <= Wc[15:12];
	 end
	 else
	   sound_out <= 16'h0000;
      end

      if (osc_en_d) begin
	 if (current_osc == oscs_enabled && !refreshing) begin
	    nref = 1'b1;
	    ncref = 1'b0;
	 end
	 else if (refreshing) begin
	    if (current_refresh) begin
	       nref = 1'b0;
	       nc = 5'd0;
	    end
	    else
	      ncref = 1'b1;
	 end
	 else
	   nc = current_osc + 5'd1;

	 current_osc <= nc;
	 refreshing <= nref;
	 current_refresh <= ncref;
	 adv = nc != current_osc && !rst;
	 sq <= 4'd1;
      end

      if (wr && host_en) begin
	 if (reg_addr[7:5] == 3'd7) begin
	    if (reg_addr[4:0] == 5'h01)
	      oscs_enabled <= reg_data_in[5:1];
	 end
	 else if (reg_addr[7:5] != 3'd3) begin
	    if (reg_addr[4:0] == current_osc)
	      wn = do_host(wn, reg_addr[7:5], reg_data_in);
	    else if (!(adv && reg_addr[4:0] == nc)) begin
	       h_p <= 1'b1; h_i <= reg_addr[4:0]; h_f <= reg_addr[7:5]; h_d <= reg_data_in;
	       sq <= 4'd1;
	    end
	 end
      end
      else begin
	 case (reg_addr[7:5])
	   3'd0: data_out <= rsrc[55:48];
	   3'd1: data_out <= rsrc[47:40];
	   3'd2: data_out <= rsrc[39:32];
	   3'd3: data_out <= rsrc[31:24];
	   3'd4: data_out <= rsrc[23:16];
	   3'd5: data_out <= rsrc[15:8];
	   3'd6: data_out <= rsrc[7:0];
	   3'd7: case (reg_addr[1:0])
		   2'd0: begin
		      data_out <= {~irq, 1'b1, irq ? irq_fifo[irq_head] : irq_last, 1'b1};
		      if (irq && host_en) begin
			 irq_pending[irq_fifo[irq_head]] <= 1'b0;
			 irq_last <= irq_fifo[irq_head];
			 irq_head <= irq_head + 1'd1;
		      end
		   end
		   2'd1: data_out <= {2'b0, oscs_enabled, 1'b0};
		   default: ;
		 endcase
	 endcase
      end

      if (osc_en_d && !Wc[8])
	wn[31:24] = sample_data_in;

      if (adv) begin
	 wbw_p <= 1'b1; wbw_i <= current_osc; wbw_d <= wn;
	 cprev <= wn[9];
	 W <= qp;
	 if (pb)
	   b_p <= 1'b0;
      end
      else if (osc_en | osc_en_d | (wr & host_en) | wf)
	W <= wn;

      wf <= 1'b0;

      if (rst) begin
	 current_osc <= 5'd0;
	 refreshing <= 1'b0;
	 current_refresh <= 1'b0;
	 irq_pending <= 32'd0;
	 irq_head <= 5'd0;
	 irq_tail <= 5'd0;
	 irq_last <= 5'h1f;
	 sound_out <= 16'h0000;
	 clr <= 32'hffffffff;
	 wn[79:56] = 24'd0;
	 if (!wl_p)
	   W <= wn;
	 if (onset) begin
	    sq <= 4'd1;
	    if (!wl_p && current_osc != 5'd0) begin
	       wbw_p <= 1'b1; wbw_i <= current_osc; wbw_d <= wn;
	       if (onset_fast)
		 wf <= 1'b1;
	       else
		 wl_p <= 1'b1;
	    end
	 end
      end
   end
endmodule
