module sa_axi #(
    parameter WIDTH = 16,
    parameter SIZE = 4,
    parameter ADDR_WIDTH = 32,
    parameter CNT_WIDTH = 16,
    localparam DATA_WIDTH = SIZE * WIDTH
)(
    input logic clk,
    input logic rst_n,

    input logic i_start_b,
    input logic i_start_a,
    input logic [ADDR_WIDTH-1:0] i_addr_b,
    input logic [ADDR_WIDTH-1:0] i_addr_a,
    input logic [ADDR_WIDTH-1:0] i_addr_c,
    input logic [CNT_WIDTH-1:0] i_count,
    output logic o_busy,
    output logic o_done,

    output logic [ADDR_WIDTH-1:0]        m_axi_awaddr,
    output logic                         m_axi_awid,
    output logic [7:0]                   m_axi_awlen,
    output logic [2:0]                   m_axi_awsize,
    output logic [1:0]                   m_axi_awburst,
    output logic [2:0]                   m_axi_awprot,
    output logic                         m_axi_awvalid,
    input  logic                         m_axi_awready,

    output logic [DATA_WIDTH-1:0]        m_axi_wdata,
    output logic [DATA_WIDTH/8-1:0]      m_axi_wstrb,
    output logic                         m_axi_wlast,
    output logic                         m_axi_wvalid,
    input  logic                         m_axi_wready,

    input  logic [1:0]                   m_axi_bresp,
    input  logic                         m_axi_bid,
    input  logic                         m_axi_bvalid,
    output logic                         m_axi_bready,

    output logic [ADDR_WIDTH-1:0]        m_axi_araddr,
    output logic                         m_axi_arid,
    output logic [7:0]                   m_axi_arlen,
    output logic [2:0]                   m_axi_arsize,
    output logic [1:0]                   m_axi_arburst,
    output logic [2:0]                   m_axi_arprot,
    output logic                         m_axi_arvalid,
    input  logic                         m_axi_arready,

    input  logic [DATA_WIDTH-1:0]        m_axi_rdata,
    input  logic                         m_axi_rid,
    input  logic [1:0]                   m_axi_rresp,
    input  logic                         m_axi_rlast,
    input  logic                         m_axi_rvalid,
    output logic                         m_axi_rready
);

localparam CNT_SHIFT = $clog2(SIZE * DATA_WIDTH / 8);
localparam ROW_WIDTH = SIZE > 1 ? $clog2(SIZE) : 1;

logic is_b;
logic rd_last;
logic [ROW_WIDTH-1:0] wr_cnt;

assign m_axi_arid = 1'b0;
assign m_axi_arburst = 2'b01;
assign m_axi_arlen = SIZE - 1;
assign m_axi_arsize = $clog2(DATA_WIDTH / 8);
assign m_axi_arprot = '0;

assign m_axi_awid = 1'b0;
assign m_axi_awburst = 2'b01;
assign m_axi_awlen = SIZE - 1;
assign m_axi_awsize = $clog2(DATA_WIDTH / 8);
assign m_axi_awprot = '0;

assign m_axi_bready = 1'b1;
assign m_axi_wstrb = '1;
assign m_axi_wlast = wr_cnt == ROW_WIDTH'(SIZE - 1);
assign rd_last = m_axi_rvalid && m_axi_rready && m_axi_rlast;

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        wr_cnt <= '0;
    end else if (m_axi_wvalid && m_axi_wready) begin
        if (m_axi_wlast) begin
            wr_cnt <= '0;
        end else begin
            wr_cnt <= wr_cnt + 1'b1;
        end
    end
end

addr_gen #(
    .ADDR_WIDTH(ADDR_WIDTH),
    .CNT_WIDTH(CNT_WIDTH),
    .CNT_SHIFT(CNT_SHIFT)
) addr_gen_inst (
    .clk           (clk),
    .rst_n         (rst_n),
    .i_start_b     (i_start_b),
    .i_start_a     (i_start_a),
    .i_addr_b      (i_addr_b),
    .i_addr_a      (i_addr_a),
    .i_addr_c      (i_addr_c),
    .i_count       (i_count),
    .o_busy        (o_busy),
    .o_done        (o_done),
    .o_is_b        (is_b),
    .o_rd_addr_vld (m_axi_arvalid),
    .o_rd_addr     (m_axi_araddr),
    .i_rd_addr_rdy (m_axi_arready),
    .i_rd_last     (rd_last),
    .o_wr_addr_vld (m_axi_awvalid),
    .o_wr_addr     (m_axi_awaddr),
    .i_wr_addr_rdy (m_axi_awready),
    .i_wr_resp_vld (m_axi_bvalid)
);

sa_flow_ctl #(
    .WIDTH(WIDTH),
    .SIZE(SIZE)
) sa_flow_ctl_inst (
    .clk    (clk),
    .rst_n  (rst_n),
    .i_vld  (m_axi_rvalid),
    .is_b   (is_b),
    .i_data (m_axi_rdata),
    .o_rdy  (m_axi_rready),
    .o_vld  (m_axi_wvalid),
    .o_data (m_axi_wdata),
    .i_rdy  (m_axi_wready)
);

endmodule
