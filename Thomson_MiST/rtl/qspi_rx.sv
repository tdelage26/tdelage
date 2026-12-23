module qspi_rx
(
	input            clk_sys,
	input            QCSn,
	input            QSCK,
	input      [3:0] QDAT,

	output reg       wr = 0,
	output reg [7:0] dout = 0
);

localparam QSPI_WRITE = 8'h41;

reg [3:0] hi;
reg [7:0] data;
reg       strobe = 0;
reg       nibble, cmd_got, cmd_write;

always @(negedge QSCK, posedge QCSn) begin
	if (QCSn) begin
		nibble    <= 0;
		cmd_got   <= 0;
		cmd_write <= 0;
	end
	else begin
		nibble <= ~nibble;
		if (~nibble) hi <= QDAT;
		else if (~cmd_got) begin
			cmd_got   <= 1;
			cmd_write <= ({hi, QDAT} == QSPI_WRITE);
		end
		else if (cmd_write) begin
			data   <= {hi, QDAT};
			strobe <= ~strobe;
		end
	end
end

reg [2:0] strobeD = 0;

always @(posedge clk_sys) begin
	strobeD <= {strobeD[1:0], strobe};
	wr      <= 0;
	if (strobeD[2] ^ strobeD[1]) begin
		wr   <= 1;
		dout <= data;
	end
end

endmodule
