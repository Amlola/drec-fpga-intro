module sr #(
    parameter WIDTH = 16,
    parameter LENGTH = 1
)(
    input logic clk,
    input logic rst_n,
    input logic i_valid,
    input logic [WIDTH-1:0] i_data,

    output logic o_valid,
    output logic [WIDTH-1:0] o_data
);

logic [WIDTH-1:0] reg_data [0:LENGTH-1];
logic reg_valid [0:LENGTH-1];

always_ff @(posedge clk) begin
    reg_data[0] <= i_data;
    reg_valid[0] <= rst_n && i_valid;

    for (int i = 1; i < LENGTH; i++) begin
        reg_data[i] <= reg_data[i-1];
        reg_valid[i] <= rst_n && reg_valid[i-1];
    end
end

assign o_data = reg_data[LENGTH-1];
assign o_valid = reg_valid[LENGTH-1];

endmodule
