module axis_fifo #(
    parameter DATA_WIDTH = 32,
    parameter DEPTH = 8
)(
    input logic clk,
    input logic rst_n,

    input logic s_axis_tvalid,
    output logic s_axis_tready,
    input logic [DATA_WIDTH-1:0] s_axis_tdata,
    input logic [DATA_WIDTH/8-1:0] s_axis_tkeep,
    input logic s_axis_tlast,

    output logic m_axis_tvalid,
    input logic m_axis_tready,
    output logic [DATA_WIDTH-1:0] m_axis_tdata,
    output logic [DATA_WIDTH/8-1:0] m_axis_tkeep,
    output logic m_axis_tlast
);

localparam KEEP_WIDTH = DATA_WIDTH/8;

logic full;
logic empty;

assign s_axis_tready = rst_n && !full;
assign m_axis_tvalid = rst_n && !empty;

fifo #(
    .DATAW(DATA_WIDTH + KEEP_WIDTH + 1),
    .DEPTH(DEPTH)
) fifo_inst (
    .clk(clk),
    .rst_n(rst_n),
    .i_wr_en(s_axis_tvalid && s_axis_tready),
    .i_rd_en(m_axis_tvalid && m_axis_tready),
    .i_wr_data({s_axis_tlast, s_axis_tkeep, s_axis_tdata}),
    .o_rd_data({m_axis_tlast, m_axis_tkeep, m_axis_tdata}),
    .o_wr_full(full),
    .o_rd_empty(empty)
);

endmodule
