module sa_top #(
    parameter WIDTH = 16,
    parameter SIZE  = 4
)(
    input logic clk,
    input logic rst_n,

    input logic i_a_vld,
    input logic i_c_vld,
    input logic i_we,
    input logic [SIZE-1:0][WIDTH-1:0] i_a,

    output logic o_c_vld,
    output logic [SIZE-1:0][WIDTH-1:0] o_c
);

localparam COL_BITS = SIZE > 1 ? $clog2(SIZE) : 1;

logic [COL_BITS-1:0] b_col;
logic b_vld;

logic [SIZE-1:0][WIDTH-1:0] core_a;
logic [SIZE-1:0] core_a_vld;
logic [SIZE-1:0] core_we;
logic [SIZE-1:0] core_c_vld_in;

logic [SIZE-1:0][WIDTH-1:0] core_c;
logic [SIZE-1:0] core_c_vld_out;
logic [SIZE-1:0] out_vld;

assign b_vld = i_a_vld && !i_c_vld;

always_ff @(posedge clk) begin
    if (!rst_n) begin
        b_col <= '0;
    end else if (b_vld) begin
        b_col <= b_col == COL_BITS'(SIZE-1) ? '0 : b_col + 1'b1;
    end
end

assign core_a[0] = i_a[0];
assign core_a_vld[0] = i_a_vld;

for (genvar row = 1; row < SIZE; row++) begin
    sr #(
        .WIDTH(WIDTH),
        .LENGTH(row)
    ) sr_in_inst (
        .clk     (clk),
        .rst_n   (rst_n),
        .i_data  (i_a[row]),
        .i_valid (i_a_vld),
        .o_data  (core_a[row]),
        .o_valid (core_a_vld[row])
    );
end

for (genvar col = 0; col < SIZE; col++) begin
    logic select_col;
    logic col_selected;
    logic delayed_we;

    assign select_col = b_vld && b_col == COL_BITS'(SIZE-1-col);

    delay_line #(
        .WIDTH(3),
        .LENGTH(col)
    ) delay_line_inst (
        .clk    (clk),
        .rst_n  (rst_n),
        .i_data ({i_c_vld, select_col, i_we}),
        .o_data ({core_c_vld_in[col], col_selected, delayed_we})
    );

    assign core_we[col] = col_selected && (i_we || delayed_we);
end

sa_core #(
    .WIDTH(WIDTH),
    .SIZE(SIZE)
) sa_core_inst (
    .clk     (clk),
    .rst_n   (rst_n),
    .i_a     (core_a),
    .i_a_vld (core_a_vld),
    .i_we    (core_we),
    .i_c_vld (core_c_vld_in),
    .o_c     (core_c),
    .o_c_vld (core_c_vld_out)
);

for (genvar col = 0; col < SIZE; col++) begin
    sr #(
        .WIDTH(WIDTH),
        .LENGTH(SIZE-col)
    ) sr_out_inst (
        .clk     (clk),
        .rst_n   (rst_n),
        .i_data  (core_c[col]),
        .i_valid (core_c_vld_out[col]),
        .o_data  (o_c[SIZE-1-col]),
        .o_valid (out_vld[col])
    );
end

assign o_c_vld = &out_vld;

endmodule
