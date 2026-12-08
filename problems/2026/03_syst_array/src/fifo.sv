module fifo #(
    parameter DATAW = 16,
    parameter DEPTH = 8
)(
    input logic clk,
    input logic rst_n,
    input logic i_wr_en,
    input logic i_rd_en,
    input logic [DATAW-1:0] i_wr_data,

    output logic [DATAW-1:0] o_rd_data,
    output logic o_rd_empty,
    output logic o_wr_full
);

localparam ADDRW = DEPTH > 1 ? $clog2(DEPTH) : 1;

logic [DATAW-1:0] mem [0:DEPTH-1];
logic [ADDRW:0] rd_ptr;
logic [ADDRW:0] wr_ptr;
logic [ADDRW-1:0] rd_addr;
logic [ADDRW-1:0] wr_addr;

assign rd_addr = rd_ptr[ADDRW-1:0];
assign wr_addr = wr_ptr[ADDRW-1:0];
assign o_rd_data = mem[rd_addr];
assign o_rd_empty = rd_ptr == wr_ptr;
assign o_wr_full = rd_addr == wr_addr && rd_ptr[ADDRW] != wr_ptr[ADDRW];

function automatic logic [ADDRW:0] next_ptr(input logic [ADDRW:0] ptr);
    if (ptr[ADDRW-1:0] == ADDRW'(DEPTH-1)) begin
        return {~ptr[ADDRW], {ADDRW{1'b0}}};
    end
    return ptr + 1'b1;
endfunction

always_ff @(posedge clk) begin
    if (!rst_n) begin
        rd_ptr <= '0;
        wr_ptr <= '0;
    end else begin
        if (i_wr_en && !o_wr_full) begin
            mem[wr_addr] <= i_wr_data;
            wr_ptr <= next_ptr(wr_ptr);
        end
        if (i_rd_en && !o_rd_empty) begin
            rd_ptr <= next_ptr(rd_ptr);
        end
    end
end

endmodule
