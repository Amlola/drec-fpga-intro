`timescale 1ns/1ps

module sa_flow_tb #(
    parameter SIZE = 4,
    parameter WIDTH = 16,
    parameter FIFO_DEPTH = 2*SIZE + 1
);

localparam TESTS = 4;

typedef logic [SIZE-1:0][WIDTH-1:0] row_t;

logic clk = 0;
logic rst_n = 0;
logic i_vld = 0;
logic is_b = 0;
logic i_rdy = 0;
row_t i_data;
logic o_rdy;
logic o_vld;
row_t o_data;

sa_flow_ctl #(
    .SIZE(SIZE),
    .WIDTH(WIDTH),
    .FIFO_DEPTH(FIFO_DEPTH)
) sa_flow_ctl_inst (
    .clk(clk),
    .rst_n(rst_n),
    .i_vld(i_vld),
    .is_b(is_b),
    .i_data(i_data),
    .o_rdy(o_rdy),
    .o_vld(o_vld),
    .o_data(o_data),
    .i_rdy(i_rdy)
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

bit stalled;
row_t held_data;
int input_stalls;
int output_stalls;

always @(posedge clk) begin
    if (!rst_n) begin
        if (o_vld !== 1'b0) begin
            $fatal(1, "FAIL: valid during reset");
        end
    end else begin
        if (o_rdy !== (is_b || sent - received < FIFO_DEPTH)) begin
            $fatal(1, "FAIL: ready with %0d outstanding rows", sent - received);
        end
        if (stalled && (o_vld !== 1'b1 || o_data !== held_data)) begin
            $fatal(1, "FAIL: output changed while ready was low");
        end
        stalled = o_vld && !i_rdy;
        held_data = o_data;
        if (stalled) begin
            output_stalls++;
        end
        if (i_vld && !o_rdy) begin
            input_stalls++;
        end
        if (o_vld && i_rdy) begin
            check_row(o_data);
        end
    end
end

initial begin
    repeat (6*FIFO_DEPTH + 2*SIZE) @(negedge clk);
    forever begin
        repeat (14) @(negedge clk);
        i_rdy = 1;
        repeat (9) @(negedge clk);
        i_rdy = 0;
    end
end

task automatic send(
    input bit weight,
    input row_t data
);
    is_b = weight;
    i_vld = 1;
    i_data = data;
    do @(posedge clk); while (!o_rdy);
    @(negedge clk);
    i_vld = 0;
endtask

initial begin
    repeat (2000) @(posedge clk);
    $fatal(1, "FAIL: timeout at row %0d", received);
end

initial begin
    row_t column;
    row_t product;
    bit idle;

    $dumpfile("dump.vcd");
    $dumpvars(0, sa_flow_tb);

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
            send(1, column);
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
            send(0, a[row]);
            sent++;
        end
    end

    wait (received == sent);
    repeat (2*SIZE + FIFO_DEPTH + 23) @(negedge clk);
    
    if (TESTS*SIZE > FIFO_DEPTH && (input_stalls == 0 || output_stalls == 0)) begin
        $fatal(1, "FAIL: expected backpressure on input and output");
    end

    $display("OK: %0d rows", received);
    $finish;
end

endmodule
