module addr_gen #(
    parameter ADDR_WIDTH = 32,
    parameter CNT_WIDTH = 16,
    parameter CNT_SHIFT = 5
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
    output logic o_is_b,

    output logic o_rd_addr_vld,
    output logic [ADDR_WIDTH-1:0] o_rd_addr,
    input logic i_rd_addr_rdy,
    input logic i_rd_last,

    output logic o_wr_addr_vld,
    output logic [ADDR_WIDTH-1:0] o_wr_addr,
    input logic i_wr_addr_rdy,
    input logic i_wr_resp_vld
);

logic [ADDR_WIDTH-1:0] rd_base;
logic [ADDR_WIDTH-1:0] wr_base;
logic [CNT_WIDTH-1:0] last_cnt;
logic [CNT_WIDTH-1:0] rd_addr_cnt;
logic [CNT_WIDTH-1:0] wr_addr_cnt;
logic [CNT_WIDTH-1:0] wr_resp_cnt;

logic start;
logic rd_addr_fire;
logic wr_addr_fire;
logic wr_resp;

assign start = !o_busy && (i_start_b || (i_start_a && i_count != 0));
assign rd_addr_fire = o_rd_addr_vld && i_rd_addr_rdy;
assign wr_addr_fire = o_wr_addr_vld && i_wr_addr_rdy;
assign wr_resp = o_busy && !o_is_b && i_wr_resp_vld;

assign o_rd_addr = rd_base + (ADDR_WIDTH'(rd_addr_cnt) << CNT_SHIFT);
assign o_wr_addr = wr_base + (ADDR_WIDTH'(wr_addr_cnt) << CNT_SHIFT);

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        rd_base <= '0;
        wr_base <= '0;
        last_cnt <= '0;
        o_is_b <= 1'b0;
    end else if (start) begin
        rd_base <= i_start_b ? i_addr_b : i_addr_a;
        wr_base <= i_addr_c;
        last_cnt <= i_start_b ? '0 : i_count - 1'b1;
        o_is_b <= i_start_b;
    end
end

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        rd_addr_cnt <= '0;
        wr_addr_cnt <= '0;
        wr_resp_cnt <= '0;
    end else if (start) begin
        rd_addr_cnt <= '0;
        wr_addr_cnt <= '0;
        wr_resp_cnt <= '0;
    end else begin
        if (rd_addr_fire) begin
            rd_addr_cnt <= rd_addr_cnt + 1'b1;
        end
        if (wr_addr_fire) begin
            wr_addr_cnt <= wr_addr_cnt + 1'b1;
        end
        if (wr_resp) begin
            wr_resp_cnt <= wr_resp_cnt + 1'b1;
        end
    end
end

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        o_busy <= 1'b0;
        o_done <= 1'b0;
        o_rd_addr_vld <= 1'b0;
        o_wr_addr_vld <= 1'b0;
    end else if (start) begin
        o_busy <= 1'b1;
        o_done <= 1'b0;
        o_rd_addr_vld <= 1'b1;
        o_wr_addr_vld <= !i_start_b;
    end else begin
        if (rd_addr_fire) begin
            o_rd_addr_vld <= 1'b0;
        end
        if (wr_addr_fire) begin
            o_wr_addr_vld <= 1'b0;
        end
        if (wr_resp && wr_resp_cnt != last_cnt) begin
            o_rd_addr_vld <= 1'b1;
            o_wr_addr_vld <= 1'b1;
        end
        if ((o_busy && o_is_b && i_rd_last) || (wr_resp && wr_resp_cnt == last_cnt)) begin
            o_busy <= 1'b0;
            o_done <= 1'b1;
        end
    end
end

endmodule
