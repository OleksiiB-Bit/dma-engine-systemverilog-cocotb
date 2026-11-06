module apb_fifo #(
	parameter int DATA_WIDTH = 8,
	parameter int DEPTH = 16
)(
	input logic pclk,
	input logic presetn,
	input logic [3:0] paddr,
	input logic psel,
	input logic penable,
	input logic pwrite,
	input logic [DATA_WIDTH-1:0] pwdata,
	output logic [DATA_WIDTH-1:0] prdata,
	output logic pready
);

logic fifo_wr_en;
logic fifo_rd_en;
logic [DATA_WIDTH-1:0] fifo_dout;
logic fifo_full;
logic fifo_empty;

logic [$clog2(DEPTH):0] fifo_count;

fifo #(
	.DATA_WIDTH(DATA_WIDTH),
	.DEPTH(DEPTH)
) u_fifo (
	.clk(pclk),
	.reset(~presetn),
	.wr_en(fifo_wr_en),
	.rd_en(fifo_rd_en),
	.dout(fifo_dout),
	.din(pwdata),
	.full(fifo_full),
	.empty(fifo_empty)
);


typedef enum logic [1:0]{
	ST_IDLE = 2'b00,
	ST_SETUP = 2'b01,
	ST_ACCESS = 2'b10
} apb_state_t;

apb_state_t state, next_state;

always_ff @(posedge pclk or negedge presetn) begin
	if (!presetn) begin
		state <= ST_IDLE;
	end else begin
		state <= next_state;
	end
end

always_comb begin
	next_state = state;
	case(state)
		ST_IDLE: begin
			if (psel) begin
				next_state = ST_SETUP;
			end
		end
		ST_SETUP: begin
			if (psel && penable) begin
				next_state = ST_ACCESS;
			end else if (!psel) begin
				next_state = ST_IDLE;
			end
		end
		ST_ACCESS: begin
			if (psel) begin
				next_state = ST_SETUP;
			end else begin
				next_state = ST_IDLE;
			end
		end
		default: next_state = ST_IDLE;
	endcase
end

assign pready = 1'b1;

always_comb begin
	fifo_wr_en = 1'b0;
	fifo_rd_en = 1'b0;
	if ((state == ST_ACCESS || (psel&&penable)) && (paddr == 4'h0)) begin
		if (pwrite) begin
			fifo_wr_en = 1'b1;
		end else begin
			fifo_rd_en = 1'b1;
		end
	end
end

always_comb begin
	prdata = '0;
	if (!pwrite) begin
		case (paddr)
			4'h0: prdata = fifo_dout;
			4'h4: prdata = {{(DATA_WIDTH-2){1'b0}}, fifo_full, fifo_empty};
			4'h8: prdata = {{(DATA_WIDTH-5){1'b0}}, u_fifo.count};
			default: prdata = '0;
		endcase
	end
end

endmodule
