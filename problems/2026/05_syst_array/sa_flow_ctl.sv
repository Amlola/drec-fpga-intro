module sa_flow_ctl #(
    parameter WIDTH = 16,
    parameter SIZE = 4,
    parameter FIFO_DEPTH = 2*SIZE + 1
)(
    input logic clk,
    input logic rst_n,
    input logic i_vld,
    input logic is_b,
    input logic [SIZE-1:0][WIDTH-1:0] i_data,

    output logic o_rdy,
    output logic o_vld,
    output logic [SIZE-1:0][WIDTH-1:0] o_data,

    input logic i_rdy
);

logic ab_vld;
logic a_vld;
logic rd_en;
logic a_ready;
logic fifo_empty;
logic fifo_full;
logic c_vld;
logic [SIZE-1:0][WIDTH-1:0] c;

assign o_rdy = rst_n && (is_b || a_ready);
assign ab_vld = i_vld && o_rdy;
assign a_vld = ab_vld && !is_b;
assign o_vld = rst_n && !fifo_empty;
assign rd_en = o_vld && i_rdy;

credit_cnt #(
    .DEPTH(FIFO_DEPTH)
) credit_cnt_inst (
    .clk(clk),
    .rst_n(rst_n),
    .i_decr(a_vld),
    .i_incr(rd_en),
    .o_rdy(a_ready)
);

sa_top #(
    .WIDTH(WIDTH),
    .SIZE(SIZE)
) sa_top_inst (
    .clk(clk),
    .rst_n(rst_n),
    .i_a_vld(ab_vld),
    .i_c_vld(a_vld),
    .i_we(ab_vld && is_b),
    .i_a(i_data),
    .o_c_vld(c_vld),
    .o_c(c)
);

fifo #(
    .DATAW(SIZE*WIDTH),
    .DEPTH(FIFO_DEPTH)
) fifo_inst (
    .clk(clk),
    .rst_n(rst_n),
    .i_wr_en(c_vld && !fifo_full),
    .i_rd_en(rd_en),
    .i_wr_data(c),
    .o_rd_data(o_data),
    .o_rd_empty(fifo_empty),
    .o_wr_full(fifo_full)
);

endmodule
