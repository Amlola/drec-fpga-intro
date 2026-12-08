module credit_cnt #(
    parameter DEPTH = 8
)(
    input logic clk,
    input logic rst_n,
    input logic i_decr,
    input logic i_incr,

    output logic o_rdy
);

localparam COUNT_WIDTH = $clog2(DEPTH+1);
logic [COUNT_WIDTH-1:0] free_slots;

assign o_rdy = free_slots != 0;

always_ff @(posedge clk) begin
    if (!rst_n) begin
        free_slots <= COUNT_WIDTH'(DEPTH);
    end else if (i_decr != i_incr) begin
        free_slots <= i_incr ? free_slots + 1'b1 : free_slots - 1'b1;
    end
end

endmodule
