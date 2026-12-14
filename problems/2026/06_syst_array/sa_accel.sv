module sa_accel #(
    parameter WIDTH = 16,
    parameter SIZE = 4,
    parameter ADDR_WIDTH = 32,
    parameter CNT_WIDTH = 16,
    localparam DATA_WIDTH = SIZE * WIDTH
)(
    input logic clk,
    input logic rst_n,

    input  logic [31:0]                 s_axil_araddr,
    input  logic [2:0]                  s_axil_arprot,
    input  logic                        s_axil_arvalid,
    output logic                        s_axil_arready,

    output logic [31:0]                 s_axil_rdata,
    output logic [1:0]                  s_axil_rresp,
    output logic                        s_axil_rvalid,
    input  logic                        s_axil_rready,

    input  logic [31:0]                 s_axil_awaddr,
    input  logic [2:0]                  s_axil_awprot,
    input  logic                        s_axil_awvalid,
    output logic                        s_axil_awready,

    input  logic [31:0]                 s_axil_wdata,
    input  logic [3:0]                  s_axil_wstrb,
    input  logic                        s_axil_wvalid,
    output logic                        s_axil_wready,

    output logic [1:0]                  s_axil_bresp,
    output logic                        s_axil_bvalid,
    input  logic                        s_axil_bready,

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

localparam CTRL   = 32'h00;
localparam STATUS = 32'h04;
localparam ADDR_B = 32'h08;
localparam ADDR_A = 32'h0c;
localparam ADDR_C = 32'h10;
localparam COUNT  = 32'h14;
localparam INFO   = 32'h18;

logic [31:0] reg_rd_addr;
logic reg_rd_en;
logic [31:0] reg_rd_data;
logic reg_rd_okay;

logic [31:0] reg_wr_addr;
logic [31:0] reg_wr_data;
logic [3:0] reg_wr_strb;
logic reg_wr_en;
logic reg_wr_okay;

logic [ADDR_WIDTH-1:0] addr_b;
logic [ADDR_WIDTH-1:0] addr_a;
logic [ADDR_WIDTH-1:0] addr_c;
logic [CNT_WIDTH-1:0] count;
logic start_b;
logic start_a;
logic busy;
logic done;

logic [31:0] rd_addr;
logic [31:0] wr_addr;
logic [31:0] mask;
logic [31:0] wr_data;

assign rd_addr = {reg_rd_addr[31:2], 2'b00};
assign wr_addr = {reg_wr_addr[31:2], 2'b00};

for (genvar i = 0; i < 4; i++) begin
    assign mask[8*i +: 8] = {8{reg_wr_strb[i]}};
end

assign wr_data = reg_wr_data & mask;

assign start_b = reg_wr_en && wr_addr == CTRL && reg_wr_strb[0] &&
                 !busy && reg_wr_data[1:0] == 2'b01;
assign start_a = reg_wr_en && wr_addr == CTRL && reg_wr_strb[0] &&
                 !busy && reg_wr_data[1:0] == 2'b10 && count != 0;

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        addr_b <= '0;
        addr_a <= '0;
        addr_c <= '0;
        count <= '0;
        reg_wr_okay <= 1'b0;
    end else if (reg_wr_en) begin
        reg_wr_okay <= 1'b1;
        case (wr_addr)
            CTRL: reg_wr_okay <= !reg_wr_strb[0] || reg_wr_data[1:0] == 0 || start_b || start_a;
            ADDR_B: addr_b <= (addr_b & ~ADDR_WIDTH'(mask)) | ADDR_WIDTH'(wr_data);
            ADDR_A: addr_a <= (addr_a & ~ADDR_WIDTH'(mask)) | ADDR_WIDTH'(wr_data);
            ADDR_C: addr_c <= (addr_c & ~ADDR_WIDTH'(mask)) | ADDR_WIDTH'(wr_data);
            COUNT:  count <= (count & ~CNT_WIDTH'(mask)) | CNT_WIDTH'(wr_data);
            default: reg_wr_okay <= 1'b0;
        endcase
    end
end

always_ff @(posedge clk) begin
    if (reg_rd_en) begin
        reg_rd_okay <= 1'b1;
        case (rd_addr)
            CTRL:   reg_rd_data <= '0;
            STATUS: reg_rd_data <= {30'b0, done, busy};
            ADDR_B: reg_rd_data <= 32'(addr_b);
            ADDR_A: reg_rd_data <= 32'(addr_a);
            ADDR_C: reg_rd_data <= 32'(addr_c);
            COUNT:  reg_rd_data <= 32'(count);
            INFO:   reg_rd_data <= {16'(SIZE), 16'(WIDTH)};
            default: begin
                reg_rd_data <= '0;
                reg_rd_okay <= 1'b0;
            end
        endcase
    end
end

axil2reg axil2reg_inst (.*);

sa_axi #(
    .WIDTH(WIDTH),
    .SIZE(SIZE),
    .ADDR_WIDTH(ADDR_WIDTH),
    .CNT_WIDTH(CNT_WIDTH)
) sa_axi_inst (
    .i_start_b (start_b),
    .i_start_a (start_a),
    .i_addr_b  (addr_b),
    .i_addr_a  (addr_a),
    .i_addr_c  (addr_c),
    .i_count   (count),
    .o_busy    (busy),
    .o_done    (done),
    .*
);

endmodule
