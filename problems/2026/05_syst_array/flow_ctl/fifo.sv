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
localparam COUNTW = $clog2(DEPTH+1);

logic [DATAW-1:0] mem [0:DEPTH-1];
logic [ADDRW-1:0] rd_ptr;
logic [ADDRW-1:0] wr_ptr;
logic [COUNTW-1:0] count;
logic rd_en;
logic wr_en;

assign o_rd_data = mem[rd_ptr];
assign o_rd_empty = count == 0;
assign o_wr_full = count == COUNTW'(DEPTH);
assign rd_en = i_rd_en && !o_rd_empty;
assign wr_en = i_wr_en && !o_wr_full;

always_ff @(posedge clk) begin
    if (!rst_n) begin
        rd_ptr <= '0;
        wr_ptr <= '0;
        count <= '0;
    end else begin
        if (rd_en) begin
            rd_ptr <= rd_ptr == ADDRW'(DEPTH-1) ? '0 : rd_ptr + 1'b1;
        end
        if (wr_en) begin
            mem[wr_ptr] <= i_wr_data;
            wr_ptr <= wr_ptr == ADDRW'(DEPTH-1) ? '0 : wr_ptr + 1'b1;
        end

        if (wr_en && !rd_en) begin
            count <= count + 1'b1;
        end else if (rd_en && !wr_en) begin
            count <= count - 1'b1;
        end
    end
end

endmodule
