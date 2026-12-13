module sa_core #(
    parameter WIDTH = 16,
    parameter SIZE = 4
)(
    input logic clk,
    input logic rst_n,
    input logic [SIZE-1:0][WIDTH-1:0] i_a,
    input logic [SIZE-1:0] i_a_vld,
    input logic [SIZE-1:0] i_c_vld,
    input logic [SIZE-1:0] i_we,

    output logic [SIZE-1:0][WIDTH-1:0] o_c,
    output logic [SIZE-1:0] o_c_vld
);

logic [WIDTH-1:0] a [0:SIZE-1][0:SIZE];
logic a_vld [0:SIZE-1][0:SIZE];

for (genvar row = 0; row < SIZE; row++) begin
    assign a[row][0] = i_a[row];
    assign a_vld[row][0] = i_a_vld[row];
end

for (genvar col = 0; col < SIZE; col++) begin
    logic [WIDTH-1:0] c [0:SIZE];
    logic c_vld [0:SIZE];
    logic we [0:SIZE];
    assign c[0] = '0;
    assign c_vld[0] = i_c_vld[col];
    assign we[0] = i_we[col];

    for (genvar row = 0; row < SIZE; row++) begin
        pe #(
            .WIDTH(WIDTH)
        ) pe_inst (
            .clk     (clk),
            .rst_n   (rst_n),
            .i_a     (a[row][col]),
            .i_a_vld (a_vld[row][col]),
            .o_a     (a[row][col+1]),
            .o_a_vld (a_vld[row][col+1]),
            .i_c     (c[row]),
            .i_c_vld (c_vld[row]),
            .i_we    (we[row]),
            .o_we    (we[row+1]),
            .o_c     (c[row+1]),
            .o_c_vld (c_vld[row+1])
        );
    end

    assign o_c[col] = c[SIZE];
    assign o_c_vld[col] = c_vld[SIZE];
end

endmodule
