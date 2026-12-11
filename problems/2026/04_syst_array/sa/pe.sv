module pe #(
    parameter WIDTH = 16
)(
    input logic clk,
    input logic rst_n,
    input logic [WIDTH-1:0] i_a,
    input logic [WIDTH-1:0] i_c,
    input logic i_a_vld,
    input logic i_c_vld,
    input logic i_we,

    output logic [WIDTH-1:0] o_a,
    output logic [WIDTH-1:0] o_c,
    output logic o_a_vld,
    output logic o_c_vld,
    output logic o_we
);

logic [WIDTH-1:0] b;

always_ff @(posedge clk) begin
    if (i_we) begin
        b <= i_a;
    end
    
    o_we <= rst_n && i_we;
    o_a <= i_a;
    o_c <= i_c + i_a * b;
    o_a_vld <= rst_n && i_a_vld;
    o_c_vld <= rst_n && i_a_vld && i_c_vld;
end

endmodule
