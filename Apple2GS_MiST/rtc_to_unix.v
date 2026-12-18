module rtc_to_unix (
	input             clk,
	input      [63:0] rtc,
	output reg [32:0] timestamp = 33'd0
);

	function [6:0] bcd2bin(input [7:0] b);
		bcd2bin = b[7:4] * 4'd10 + b[3:0];
	endfunction

	function [8:0] month_days(input [3:0] m);
		case (m)
			4'd1:  month_days = 9'd0;
			4'd2:  month_days = 9'd31;
			4'd3:  month_days = 9'd59;
			4'd4:  month_days = 9'd90;
			4'd5:  month_days = 9'd120;
			4'd6:  month_days = 9'd151;
			4'd7:  month_days = 9'd181;
			4'd8:  month_days = 9'd212;
			4'd9:  month_days = 9'd243;
			4'd10: month_days = 9'd273;
			4'd11: month_days = 9'd304;
			4'd12: month_days = 9'd334;
			default: month_days = 9'd0;
		endcase
	endfunction

	reg [63:0] rtc_q;
	reg [10:0] stable = 11'd0;
	reg        latched = 1'b0;

	wire [6:0] sec   = bcd2bin(rtc_q[7:0]);
	wire [6:0] min   = bcd2bin(rtc_q[15:8]);
	wire [6:0] hour  = bcd2bin(rtc_q[23:16]);
	wire [6:0] date  = bcd2bin(rtc_q[31:24]);
	wire [6:0] month = bcd2bin(rtc_q[39:32]);
	wire [6:0] year  = bcd2bin(rtc_q[47:40]);

	wire frame_ok = (rtc_q[63:56] == 8'h40) &&
	                (month >= 7'd1) && (month <= 7'd12) &&
	                (date  >= 7'd1) && (date  <= 7'd31) &&
	                (hour  <= 7'd23) && (min <= 7'd59) && (sec <= 7'd59) &&
	                (year  <= 7'd99);

	wire        leap      = (year[1:0] == 2'b00);
	wire [16:0] days      = 17'd10957 + year * 9'd365 + ((year + 7'd3) >> 2)
	                      + month_days(month[3:0])
	                      + ((leap && month > 7'd2) ? 17'd1 : 17'd0)
	                      + date - 17'd1;
	wire [31:0] unix_secs = days * 32'd86400 + hour * 32'd3600 + min * 32'd60 + sec;

	reg [31:0] unix_r;

	always @(posedge clk) begin
		rtc_q  <= rtc;
		unix_r <= unix_secs;

		if (rtc_q != rtc) stable <= 11'd0;
		else if (!stable[10]) stable <= stable + 11'd1;

		if (!latched && stable[10] && frame_ok) begin
			timestamp <= {1'b1, unix_r};
			latched   <= 1'b1;
		end
	end

endmodule
