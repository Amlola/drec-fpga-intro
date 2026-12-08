`timescale 1ns/1ps

module sa_dummy_tb #(
    parameter SIZE = 4,
    parameter WIDTH = 16
);

localparam TESTS = 4;
localparam LATENCY = 2*SIZE;

typedef logic [SIZE-1:0][WIDTH-1:0] row_t;

logic clk = 0;
logic rst_n = 0;
logic i_a_vld = 0;
logic i_c_vld = 0;
logic i_we = 0;
row_t i_a;
logic o_c_vld;
row_t o_c;

sa_top #(
    .SIZE(SIZE),
    .WIDTH(WIDTH)
) sa_top_inst (
    .clk(clk),
    .rst_n(rst_n),
    .i_a(i_a),
    .i_a_vld(i_a_vld),
    .i_we(i_we),
    .i_c_vld(i_c_vld),
    .o_c(o_c),
    .o_c_vld(o_c_vld)
);

always #5 clk = ~clk;

row_t a [0:SIZE-1];
row_t b [0:SIZE-1];
row_t expected [0:TESTS*SIZE-1];
int sent;
int received;

task automatic check_row(input row_t data);
    if (received >= sent || data !== expected[received]) begin
        $fatal(1, "FAIL: row %0d, got %h expected %h", received, data, expected[received]);
    end
    received++;
endtask

logic [LATENCY-1:0] expected_vld;

always @(posedge clk) begin
    if (!rst_n) begin
        expected_vld <= '0;
    end else begin
        if (o_c_vld !== expected_vld[LATENCY-1]) begin
            $fatal(1, "FAIL: unexpected o_c_vld at row %0d", received);
        end
        if (o_c_vld) begin
            check_row(o_c);
        end
        expected_vld <= (expected_vld << 1) | LATENCY'(i_c_vld && i_a_vld);
    end
end

initial begin
    row_t column;
    row_t product;
    bit idle;

    $dumpfile("dump.vcd");
    $dumpvars(0, sa_dummy_tb);

    repeat (2) @(negedge clk);
    rst_n = 1;

    for (int test = 0; test < TESTS; test++) begin
        idle = test % 2 == 1;
        for (int row = 0; row < SIZE; row++) begin
            for (int col = 0; col < SIZE; col++) begin
                a[row][col] = WIDTH'(5*row + col*col - 11*test + row*col);
                b[row][col] = WIDTH'(3*row - 7*col + test + row*col);
            end
        end

        for (int col = 0; col < SIZE; col++) begin
            if (idle && col == 1) begin
                @(negedge clk);
            end
            for (int row = 0; row < SIZE; row++) begin
                column[row] = b[row][col];
            end
            i_a = column;
            i_a_vld = 1;
            i_we = idle || col == SIZE-1;
            @(negedge clk);
            i_a_vld = 0;
            i_we = 0;
        end

        for (int row = 0; row < SIZE; row++) begin
            if (idle && row == 1) begin
                @(negedge clk);
            end
            product = '0;
            for (int col = 0; col < SIZE; col++) begin
                for (int k = 0; k < SIZE; k++) begin
                    product[col] += a[row][k] * b[k][col];
                end
            end
            expected[sent] = product;
            i_a = a[row];
            i_a_vld = 1;
            i_c_vld = 1;
            @(negedge clk);
            i_a_vld = 0;
            i_c_vld = 0;
            sent++;
        end
    end

    repeat (LATENCY + 1) @(negedge clk);
    if (received != sent) begin
        $fatal(1, "FAIL: received %0d rows, expected %0d", received, sent);
    end
    $display("OK: %0d rows", received);
    $finish;
end

endmodule
