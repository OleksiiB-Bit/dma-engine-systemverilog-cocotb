module dma_engine #(
    parameter int ADDR_WIDTH = 8,
    parameter int DATA_WIDTH = 8
)(
    // System signals
    input  logic                  clk,
    input  logic                  rst_n,

    // AMBA APB3 Slave Interface
    input  logic [3:0]            paddr,
    input  logic                  psel,
    input  logic                  penable,
    input  logic                  pwrite,
    input  logic [DATA_WIDTH-1:0] pwdata,
    output logic [DATA_WIDTH-1:0] prdata,
    output logic                  pready,

    // System Memory Bus
    output logic [ADDR_WIDTH-1:0] mem_addr,
    output logic                  mem_read,
    output logic                  mem_write,
    output logic [DATA_WIDTH-1:0] mem_wdata,
    input  logic [DATA_WIDTH-1:0] mem_rdata
);

logic [ADDR_WIDTH-1:0] src_addr_reg;
logic [ADDR_WIDTH-1:0] dst_addr_reg;
logic [DATA_WIDTH-1:0] len_reg;
logic start_reg;

logic [ADDR_WIDTH-1:0] src_ptr;
logic [ADDR_WIDTH-1:0] dst_ptr;
logic [DATA_WIDTH-1:0] bytes_left;
logic [DATA_WIDTH-1:0] temp_buf;
logic done_flag;

typedef enum logic [2:0]{
	ST_IDLE = 3'b000,
	ST_READ_REQ = 3'b001,
	ST_READ_WAIT = 3'b010,
	ST_WRITE_REQ = 3'b011,
	ST_UPDATE = 3'b100,
	ST_DONE = 3'b101
} dma_state_temp;

dma_state_temp state, next_state;

always_ff @(posedge clk or negedge rst_n) begin
	if (!rst_n) begin
		state <= ST_IDLE;
		src_addr_reg <= '0;
		dst_addr_reg <= '0;
		len_reg <= '0;
		start_reg <= '0;
		done_flag <= '0;
		src_ptr <= '0;
		dst_ptr <= '0;
		bytes_left <= '0;
		temp_buf <= '0;
	end else begin
		state <= next_state;
		if (psel && penable && pwrite && (state==ST_IDLE)) begin
			case (paddr)
				4'h0: src_addr_reg <= pwdata;
				4'h4: dst_addr_reg <= pwdata;
				4'h8: len_reg <= pwdata;
				4'hC: begin
					start_reg <= pwdata[0];
					done_flag <= 1'b0;
				end
			endcase
		end
		case (state)
			ST_IDLE: begin
				if (start_reg && len_reg > 0) begin
					src_ptr <= src_addr_reg;
					dst_ptr <= dst_addr_reg;
					bytes_left <= len_reg;
					start_reg <= 1'b0;
				end
			end
			ST_READ_WAIT: begin
				temp_buf <= mem_rdata;
			end
			ST_UPDATE: begin
				src_ptr <= src_ptr + 1'b1;
				dst_ptr <= dst_ptr + 1'b1;
				bytes_left <= bytes_left - 1'b1;
			end
			ST_DONE: begin
				done_flag <= 1'b1;
			end
		endcase
	end
end

always_comb begin
	next_state = state;
	case (state)
		ST_IDLE: begin
			if (start_reg && len_reg > 0) begin
				next_state = ST_READ_REQ;
			end
		end
		ST_READ_REQ: begin
			next_state = ST_READ_WAIT;
		end
		ST_READ_WAIT: begin
			next_state = ST_WRITE_REQ;
		end
		ST_WRITE_REQ: begin
			next_state = ST_UPDATE;
		end
		ST_UPDATE: begin
			if (bytes_left > 1) begin
				next_state = ST_READ_REQ;
			end else begin
				next_state = ST_DONE;
			end
		end
		ST_DONE: begin
			next_state = ST_IDLE;
		end
		default: prdata = '0;
	endcase
	case (paddr)
		4'h0: prdata = src_addr_reg;
		4'h4: prdata = dst_addr_reg;
		4'h8: prdata = len_reg;
		4'hC: prdata = {{(DATA_WIDTH-3){1'b0}}, done_flag, (state != ST_IDLE), start_reg};
	endcase
end

always_comb begin
	pready = 1'b1;
	mem_read = (state==ST_READ_REQ);
	mem_write = (state==ST_WRITE_REQ);
	mem_wdata = temp_buf;
	mem_addr = (state==ST_WRITE_REQ) ? dst_ptr : src_ptr;
end

endmodule
