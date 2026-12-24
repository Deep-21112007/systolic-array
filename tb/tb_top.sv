
`timescale 1ns/1ps

module top_tb;

    // --------------------------------
    // Parameters
    // --------------------------------

    localparam N     = 4;
    localparam T     = 2;
    localparam W     = 8;
    localparam ACC_W = 32;

    localparam CLK_PERIOD = 10;

    // --------------------------------
    // DUT signals
    // --------------------------------

    reg wr_en;
    reg wr_sel;
    reg [$clog2(N*N)-1:0] wr_addr;

    reg signed [W-1:0] data;

    reg [$clog2(N*N)-1:0] rd_addr;

    reg clk;
    reg rst;
    reg start;

    wire done;
    wire signed [ACC_W-1:0] rd_data;

    // --------------------------------
    // DUT
    // --------------------------------

    top_module #(
        .W(W),
        .T(T),
        .N(N),
        .ACC_W(ACC_W)
    ) dut (
        .wr_en(wr_en),
        .wr_sel(wr_sel),
        .wr_addr(wr_addr),
        .data(data),
        .rd_addr(rd_addr),
        .clk(clk),
        .rst(rst),
        .start(start),
        .done(done),
        .rd_data(rd_data)
    );

    // --------------------------------
    // Clock generation
    // --------------------------------

    initial clk = 0;

    always #(CLK_PERIOD/2) clk = ~clk;

    // --------------------------------
    // Reference matrices
    // --------------------------------

    integer A [0:N-1][0:N-1];
    integer B [0:N-1][0:N-1];

    longint signed C_ref [0:N-1][0:N-1];

    integer i, j, k;

    integer test_number;
    integer errors;
    integer cycles;

    // --------------------------------
    // Write one element into input RAM
    //
    // wr_sel = 0 : A memory
    // wr_sel = 1 : B memory
    // --------------------------------

    task automatic write_element(
        input reg select_mem,
        input integer address,
        input integer value
    );
    begin
        @(negedge clk);

        wr_en   = 1;
        wr_sel  = select_mem;
        wr_addr = address;
        data    = value;

        @(negedge clk);

        wr_en = 0;
    end
    endtask

    // --------------------------------
    // Generate test matrices
    // --------------------------------

    task automatic generate_matrices(
        input integer mode
    );
    begin

        for (integer r = 0; r < N; r = r+1) begin
            for (integer c = 0; c < N; c = c+1) begin

                case(mode)

                    // Distinct positive and negative values
                    0: begin
                        A[r][c] = r*N + c - 7;
                        B[r][c] = 9 - r*N - c;
                    end

                    // Random signed values
                    1: begin
                        A[r][c] = $urandom_range(16,0) - 8;
                        B[r][c] = $urandom_range(16,0) - 8;
                    end

                    // Constant negative and positive values
                    2: begin
                        A[r][c] = -3;
                        B[r][c] = 2;
                    end

                    // Different deterministic pattern
                    3: begin
                        A[r][c] = (r*3 - c*2);
                        B[r][c] = (c*4 - r*3);
                    end

                    default: begin
                        A[r][c] = 0;
                        B[r][c] = 0;
                    end

                endcase

            end
        end

    end
    endtask

    // --------------------------------
    // Calculate software reference
    // --------------------------------

    task automatic calculate_reference;
    begin

        for (integer r = 0; r < N; r = r+1) begin
            for (integer c = 0; c < N; c = c+1) begin

                C_ref[r][c] = 0;

                for (integer x = 0; x < N; x = x+1) begin
                    C_ref[r][c] =
                        C_ref[r][c] +
                        A[r][x] * B[x][c];
                end

            end
        end

    end
    endtask

    // --------------------------------
    // Load complete matrices into DUT
    // --------------------------------

    task automatic load_matrices;
    begin

        // Write A

        for (integer r = 0; r < N; r = r+1) begin
            for (integer c = 0; c < N; c = c+1) begin

                write_element(
                    1'b0,
                    r*N + c,
                    A[r][c]
                );

            end
        end

        // Write B

        for (integer r = 0; r < N; r = r+1) begin
            for (integer c = 0; c < N; c = c+1) begin

                write_element(
                    1'b1,
                    r*N + c,
                    B[r][c]
                );

            end
        end

    end
    endtask

    // --------------------------------
    // Start matrix multiplication
    // --------------------------------

    task automatic start_multiplication;
    begin

        @(negedge clk);
        start = 1;

        @(negedge clk);
        start = 0;

    end
    endtask

    // --------------------------------
    // Wait for done with timeout
    // --------------------------------

    task automatic wait_for_done;
    begin

        cycles = 0;

        while (done !== 1'b1 && cycles < 1000) begin

            @(posedge clk);
            #1;

            cycles = cycles + 1;

        end

        if (done !== 1'b1) begin

            $display("ERROR: TIMEOUT waiting for done!");
            $display("Test number = %0d", test_number);
            $display("Cycles      = %0d", cycles);

            $fatal(1, "FSM did not complete multiplication");

        end

        $display("DONE received after %0d cycles", cycles);

    end
    endtask

    // --------------------------------
    // Compare DUT result with reference
    // --------------------------------

    task automatic check_results;
    begin

        errors = 0;

        $display("");
        $display("Expected vs Actual:");
        $display("--------------------------------");

        for (integer r = 0; r < N; r = r+1) begin

            for (integer c = 0; c < N; c = c+1) begin

                @(negedge clk);

                rd_addr = r*N + c;

                // Allow combinational read to settle
                #1;

                if ($signed(rd_data) !== C_ref[r][c]) begin

                    errors = errors + 1;

                    $display(
                        "FAIL C[%0d][%0d] : Expected = %0d, Actual = %0d",
                        r, c, C_ref[r][c], $signed(rd_data)
                    );

                end
                else begin

                    $display(
                        "PASS C[%0d][%0d] = %0d",
                        r, c, $signed(rd_data)
                    );

                end

            end

        end

        $display("--------------------------------");

        if (errors == 0) begin
            $display("TEST %0d PASSED!", test_number);
        end
        else begin
            $display(
                "TEST %0d FAILED! Errors = %0d",
                test_number, errors
            );
        end

    end
    endtask

    // --------------------------------
    // Complete test sequence
    // --------------------------------

    task automatic run_test(
        input integer mode
    );
    begin

        test_number = test_number + 1;

        $display("");
        $display("================================");
        $display("STARTING TEST %0d", test_number);
        $display("================================");

        generate_matrices(mode);

        calculate_reference();

        load_matrices();

        start_multiplication();

        wait_for_done();

        check_results();

        // Give the controller a couple of clocks
        // to settle before the next test.
        repeat(2) @(negedge clk);

    end
    endtask

    // --------------------------------
    // Main test sequence
    // --------------------------------

    initial begin

        wr_en   = 0;
        wr_sel  = 0;
        wr_addr = 0;
        data    = 0;

        rd_addr = 0;

        rst   = 1;
        start = 0;

        test_number = 0;

        // Reset DUT
        repeat(4) @(negedge clk);

        rst = 0;

        repeat(2) @(negedge clk);

        // Test 1: Distinct signed values
        run_test(0);

        // Test 2: Random signed values
        run_test(1);

        // Test 3: Constant negative/positive values
        run_test(2);

        // Test 4: Different deterministic pattern
        run_test(3);

        $display("");
        $display("================================");
        $display("ALL TESTS FINISHED");
        $display("================================");

        $finish;

    end

    // --------------------------------
    // Global simulation timeout
    // --------------------------------

    initial begin
        #200000;
        $fatal(1, "GLOBAL SIMULATION TIMEOUT");
    end

endmodule
