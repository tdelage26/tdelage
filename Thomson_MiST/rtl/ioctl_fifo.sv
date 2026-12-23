module ioctl_fifo #(parameter AW = 9)
(
	input             clk,

	input             dl_download,
	input       [7:0] dl_index,
	input             dl_wr,
	input       [7:0] dl_dout,

	output reg        ioctl_download = 0,
	output reg  [7:0] ioctl_index = 0,
	output reg        ioctl_wr = 0,
	output reg [24:0] ioctl_addr = 0,
	output reg  [7:0] ioctl_dout = 0,
	input             ioctl_wait
);
(* ramstyle = "no_rw_check" *) reg [8:0] mem[0:(1<<AW)-1];
reg  [AW-1:0] wptr = 0, rptr = 0;
reg     [8:0] q;

reg        downloadD = 0;
reg        active = 0;
reg        push_start = 0, push_end = 0;
wire       index_ok = (dl_index[5:0] < 6'd4);

wire       push = push_start | (dl_wr & active) | push_end;
wire [8:0] din  = push_start      ? {7'b1000000, dl_index[1:0]} :
                  (dl_wr & active) ? {1'b0, dl_dout} : 9'h180;

always @(posedge clk) begin
	downloadD <= dl_download;

	push_start <= 0;
	if (~downloadD & dl_download & index_ok) begin
		push_start <= 1;
		active     <= 1;
	end
	if (downloadD & ~dl_download & active) push_end <= 1;
	if (push_end & ~push_start & ~dl_wr) begin
		push_end <= 0;
		active   <= 0;
	end

	if (push) begin
		mem[wptr] <= din;
		wptr      <= wptr + 1'd1;
	end
end

reg       avail = 0;
reg [3:0] gap = 0;
reg       first = 0;

always @(posedge clk) q <= mem[rptr];

always @(posedge clk) begin
	ioctl_wr <= 0;
	avail    <= (rptr != wptr);

	if (gap != 0) gap <= gap - 1'd1;
	else if (avail & ~ioctl_wait) begin
		rptr  <= rptr + 1'd1;
		avail <= 0;
		gap   <= 4'd4;
		if (~q[8]) begin
			ioctl_wr   <= 1;
			ioctl_dout <= q[7:0];
			ioctl_addr <= first ? 25'd0 : ioctl_addr + 1'd1;
			first      <= 0;
		end
		else begin
			gap <= 4'd15;
			if (q[7]) ioctl_download <= 0;
			else begin
				ioctl_download <= 1;
				ioctl_index    <= {6'd0, q[1:0]};
				first          <= 1;
			end
		end
	end
end

endmodule
