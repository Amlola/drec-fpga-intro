module delay_line #(
    parameter WIDTH  = 16,
    parameter LENGTH = 1
)(
    input logic clk,
    input logic rst_n,
    input logic [WIDTH-1:0] i_data,

    output logic [WIDTH-1:0] o_data
);

if (LENGTH > 0) begin
    logic [WIDTH-1:0] reg_data [0:LENGTH-1];

    always_ff @(posedge clk) begin
        reg_data[0] <= rst_n ? i_data : '0;
        for (int i = 1; i < LENGTH; i++) begin
            reg_data[i] <= rst_n ? reg_data[i-1] : '0;
        end
    end

    assign o_data = reg_data[LENGTH-1];
end else begin
    assign o_data = i_data;
end

endmodule
