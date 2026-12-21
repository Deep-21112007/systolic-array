
`timescale 1ns/1ps

module top_tb;

    parameter W = 8;
    parameter N = 2;
    parameter ACC_W = 32;

    reg clk;
    reg rst;
    reg start;
    wire done;

    reg signed [W-1:0] a[N*N-1:0];
    reg signed [W-1:0] b[N*N-1:0];

    wire signed [ACC_W-1:0] result[N*N-1:0];

    integer expected[N*N-1:0];

    integer i, j, k;
    integer errors;

    localparam MAX_CYCLES = 100;

    top_module #(
        .W(W),
        .N(N),
        .ACC_W(ACC_W)
    ) dut (
        .clk(clk),
        .rst(rst),
        .start(start),
        .done(done),
        .a(a),
        .b(b),
        .result(result)
    );

    initial clk = 0;
    always #5 clk = ~clk;

    task calculate_expected;
        integer r, c, x;
        begin
            for (r = 0; r < N; r = r + 1) begin
                for (c = 0; c < N; c = c + 1) begin
                    expected[N*r + c] = 0;

                    for (x = 0; x < N; x = x + 1) begin
                        expected[N*r + c] =
                            expected[N*r + c] +
                            a[N*r + x] * b[N*x + c];
                    end
                end
            end
        end
    endtask

    task run_test;
        input integer run_id;

        integer wait_cycles;
        integer idx;

        begin
            $display("\n========== RUN %0d ==========", run_id);

            @(negedge clk);
            start = 1;

            @(negedge clk);
            start = 0;

            wait_cycles = 0;

            while ((done !== 1'b1) && (wait_cycles < MAX_CYCLES)) begin
                @(negedge clk);
                wait_cycles = wait_cycles + 1;
            end

            if (done !== 1'b1) begin
                $display("ERROR: Timeout in RUN %0d", run_id);
                errors = errors + 1;
            end
            else begin
                $display("Done received after %0d cycles", wait_cycles);

                for (idx = 0; idx < N*N; idx = idx + 1) begin
                    if (result[idx] !== expected[idx]) begin
                        $display(
                            "ERROR: result[%0d] = %0d, Expected = %0d",
                            idx, result[idx], expected[idx]
                        );
                        errors = errors + 1;
                    end
                    else begin
                        $display(
                            "PASS: result[%0d] = %0d",
                            idx, result[idx]
                        );
                    end
                end
            end
        end
    endtask

    initial begin
        errors = 0;
        rst = 1;
        start = 0;

        for (i = 0; i < N*N; i = i + 1) begin
            a[i] = 0;
            b[i] = 0;
        end

        repeat (3) @(negedge clk);
        rst = 0;

        if (N == 2) begin
            a[0] = 1;
            a[1] = 2;
            a[2] = 3;
            a[3] = 4;

            b[0] = 5;
            b[1] = 6;
            b[2] = 7;
            b[3] = 8;
        end
        else begin
            for (i = 0; i < N*N; i = i + 1) begin
                a[i] = i + 1;
                b[i] = i + 5;
            end
        end

        calculate_expected();

        $display("\nExpected values for RUN 1:");

        for (i = 0; i < N*N; i = i + 1)
            $display("Expected[%0d] = %0d", i, expected[i]);

        run_test(1);

        if (N == 2) begin
            a[0] = -1;
            a[1] = 2;
            a[2] = -3;
            a[3] = 4;

            b[0] = 5;
            b[1] = -6;
            b[2] = 7;
            b[3] = -8;
        end
        else begin
            for (i = 0; i < N*N; i = i + 1) begin
                a[i] = (i % 2 == 0) ? -(i+1) : (i+1);
                b[i] = (i % 2 == 0) ? (i+5) : -(i+5);
            end
        end

        calculate_expected();

        $display("\nExpected values for RUN 2:");

        for (i = 0; i < N*N; i = i + 1)
            $display("Expected[%0d] = %0d", i, expected[i]);

        run_test(2);

        $display("\n================================");

        if (errors == 0)
            $display("       TEST PASSED!");
        else
            $display("       TEST FAILED! Errors = %0d", errors);

        $display("================================\n");

        $finish;
    end

endmodule
