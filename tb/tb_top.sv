
`timescale 1ns/1ps

module tb_top;

    parameter N = 2;
    parameter W = 8;
    parameter ACC_W = 32;

    localparam ADDR_W = $clog2(N*N);
    localparam TOTAL_ELEMENTS = N*N;
    localparam TOTAL_TARGETS = 2*N*N;

    // Your controller takes 3*N-2 computation cycles.
    // One additional write is possible on the S0 -> S1 edge.
    localparam WRITES_PER_RUN = 3*N-1;

    localparam NUM_RUNS =
        (TOTAL_TARGETS + WRITES_PER_RUN - 1) / WRITES_PER_RUN;

    reg clk, rst, start;

    reg wr_en, wr_sel;
    reg [ADDR_W-1:0] wr_addr;
    reg signed [W-1:0] data;

    reg [ADDR_W-1:0] rd_addr;

    wire done;
    wire signed [ACC_W-1:0] rd_data;

    integer A_ref [0:TOTAL_ELEMENTS-1];
    integer B_ref [0:TOTAL_ELEMENTS-1];
    integer C_ref [0:TOTAL_ELEMENTS-1];

    integer i, j, k;
    integer pair;
    integer run;
    integer cycle;
    integer target;
    integer garbage_value;

    integer errors;
    integer total_attempts;
    integer successful_busy_checks;
    integer trial_count;

    // -----------------------------------------
    // DUT
    // -----------------------------------------

    top_module #(
        .N(N),
        .W(W),
        .ACC_W(ACC_W)
    ) dut (
        .clk(clk),
        .rst(rst),
        .start(start),
        .wr_en(wr_en),
        .wr_sel(wr_sel),
        .wr_addr(wr_addr),
        .data(data),
        .rd_addr(rd_addr),
        .done(done),
        .rd_data(rd_data)
    );

    // Clock period = 10 ns
    initial clk = 0;
    always #5 clk = ~clk;


    // -----------------------------------------
    // Write one element into input memory
    // -----------------------------------------

    task write_element(
        input integer sel,
        input integer addr,
        input integer value
    );
    begin
        @(negedge clk);

        wr_en = 1;
        wr_sel = sel;
        wr_addr = addr;
        data = value;

        @(posedge clk);
        #1;

        wr_en = 0;
    end
    endtask


    // -----------------------------------------
    // Generate two different signed matrices
    // -----------------------------------------

    task generate_matrices(input integer pair_id);
    begin

        for (integer x = 0; x < TOTAL_ELEMENTS; x = x+1) begin

            // Distinct signed values for each matrix.
            // Both matrices contain negative and positive values.

            A_ref[x] = ((x*7 + pair_id*23) % 256) - 128;

            B_ref[x] = ((x*11 + pair_id*41 + 53) % 256) - 128;

        end

        // Calculate C_ref = A_ref * B_ref

        for (integer row = 0; row < N; row = row+1) begin

            for (integer col = 0; col < N; col = col+1) begin

                C_ref[N*row+col] = 0;

                for (integer t = 0; t < N; t = t+1) begin

                    C_ref[N*row+col] =
                        C_ref[N*row+col] +
                        A_ref[N*row+t] * B_ref[N*t+col];

                end
            end
        end

    end
    endtask


    // -----------------------------------------
    // Load A and B into DUT
    // -----------------------------------------

    task load_matrices;
    begin

        for (integer x = 0; x < TOTAL_ELEMENTS; x = x+1)
            write_element(0, x, A_ref[x]);

        for (integer x = 0; x < TOTAL_ELEMENTS; x = x+1)
            write_element(1, x, B_ref[x]);

    end
    endtask


    // -----------------------------------------
    // Display matrices
    // -----------------------------------------

    task display_matrices;
    begin

        $display("\nMatrix A:");

        for (integer row = 0; row < N; row = row+1) begin
            for (integer col = 0; col < N; col = col+1)
                $write("%5d ", A_ref[N*row+col]);
            $display("");
        end

        $display("\nMatrix B:");

        for (integer row = 0; row < N; row = row+1) begin
            for (integer col = 0; col < N; col = col+1)
                $write("%5d ", B_ref[N*row+col]);
            $display("");
        end

        $display("\nExpected C:");

        for (integer row = 0; row < N; row = row+1) begin
            for (integer col = 0; col < N; col = col+1)
                $write("%10d ", C_ref[N*row+col]);
            $display("");
        end

    end
    endtask


    // -----------------------------------------
    // Check output matrix
    // -----------------------------------------

    task check_results;
    begin

        $display("\nChecking output:");

        for (integer x = 0; x < TOTAL_ELEMENTS; x = x+1) begin

            rd_addr = x;
            #1;

            if (rd_data !== C_ref[x]) begin

                $display(
                    "FAIL: Address=%0d Expected=%0d Got=%0d",
                    x, C_ref[x], rd_data
                );

                errors = errors + 1;

            end
            else begin

                $display(
                    "PASS: Address=%0d Result=%0d",
                    x, rd_data
                );

            end

        end

    end
    endtask


    // =========================================
    // MAIN
    // =========================================

    initial begin

        rst = 1;
        start = 0;

        wr_en = 0;
        wr_sel = 0;
        wr_addr = 0;
        data = 0;

        rd_addr = 0;

        errors = 0;
        total_attempts = 0;
        successful_busy_checks = 0;
        trial_count = 0;


        // -------------------------------------
        // Reset
        // -------------------------------------

        repeat (2) @(posedge clk);

        @(negedge clk);
        rst = 0;


        $display("\n========================================");
        $display(" PARAMETERIZED SYSTOLIC ARRAY TESTBENCH");
        $display(" N = %0d", N);
        $display("========================================");


        // -------------------------------------
        // Run two different matrix pairs
        // -------------------------------------

        for (pair = 0; pair < 2; pair = pair+1) begin

            $display("\n\n########################################");
            $display(" MATRIX PAIR %0d", pair+1);
            $display("########################################");

            generate_matrices(pair);
            display_matrices();


            // ---------------------------------
            // Complete garbage-test coverage
            // ---------------------------------

            for (run = 0; run < NUM_RUNS; run = run+1) begin

                $display("\n----------------------------------------");
                $display("PAIR %0d | GARBAGE RUN %0d",
                         pair+1, run+1);
                $display("----------------------------------------");

                // Restore original matrices before each run.
                load_matrices();


                // ---------------------------------
                // Start computation
                // ---------------------------------

                @(negedge clk);
                start = 1;

                @(posedge clk);
                #1;
                start = 0;

                if (dut.busy !== 1'b1) begin

                    $display("FAIL: busy not asserted after start");
                    errors = errors + 1;

                end
                else begin

                    $display("PASS: busy asserted after start");

                end


                // ---------------------------------
                // Garbage writes across entire run
                // ---------------------------------

                cycle = 0;

                while (dut.busy === 1'b1) begin

                    @(negedge clk);

                    if (dut.busy === 1'b1) begin

                        // Select target memory address.
                        // First N*N targets are A.
                        // Next N*N targets are B.

                        target =
                            (run*WRITES_PER_RUN + cycle)
                            % TOTAL_TARGETS;

                        if (target < TOTAL_ELEMENTS) begin

                            wr_sel = 0;
                            wr_addr = target;

                            // Guaranteed different from original value.
                            garbage_value =
                                (A_ref[target] == 127) ?
                                -128 : A_ref[target]+1;

                        end
                        else begin

                            wr_sel = 1;
                            wr_addr = target-TOTAL_ELEMENTS;

                            garbage_value =
                                (B_ref[target-TOTAL_ELEMENTS] == 127) ?
                                -128 :
                                B_ref[target-TOTAL_ELEMENTS]+1;

                        end

                        data = garbage_value;
                        wr_en = 1;

                        // Exact behavior being tested:
                        // every attempted write must occur while busy.

                        if (dut.busy === 1'b1) begin

                            successful_busy_checks =
                                successful_busy_checks + 1;

                            total_attempts = total_attempts + 1;

                            $display(
                                "Garbage write %0d: sel=%0d addr=%0d data=%0d busy=%b",
                                cycle+1, wr_sel, wr_addr,
                                data, dut.busy
                            );

                        end
                        else begin

                            $display("FAIL: Write attempted while not busy");
                            errors = errors + 1;

                        end

                        // Wrapper samples wr_en and busy here.
                        // The final write is sampled on the same
                        // edge on which controller deasserts busy.

                        @(posedge clk);
                        #1;

                        wr_en = 0;

                        cycle = cycle + 1;

                    end

                end


                // ---------------------------------
                // Verify busy-period coverage
                // ---------------------------------

                $display(
                    "Garbage writes in this run: %0d",
                    cycle
                );

                if (cycle != WRITES_PER_RUN) begin

                    $display(
                        "FAIL: Expected %0d writes, got %0d",
                        WRITES_PER_RUN, cycle
                    );

                    errors = errors + 1;

                end
                else begin

                    $display(
                        "PASS: Writes covered complete busy period"
                    );

                end


                // ---------------------------------
                // Verify computation completed
                // ---------------------------------

                if (done !== 1'b1) begin

                    $display("FAIL: done was not asserted");
                    errors = errors + 1;

                end
                else begin

                    $display("PASS: done asserted");

                end


                // ---------------------------------
                // Verify all output elements
                // ---------------------------------

                check_results();

                trial_count = trial_count + 1;

            end

        end


        // -------------------------------------
        // Final report
        // -------------------------------------

        $display("\n\n========================================");
        $display("             FINAL REPORT");
        $display("========================================");

        $display("Matrix size              : %0d x %0d", N, N);
        $display("Matrix pairs tested      : 2");
        $display("Garbage-test runs        : %0d", trial_count);
        $display("Garbage-write attempts   : %0d", total_attempts);
        $display("Busy checks passed       : %0d", successful_busy_checks);
        $display("Errors                   : %0d", errors);

        if (errors == 0)
            $display("\nALL TESTS PASSED!");
        else
            $display("\nTEST FAILED!");

        $display("========================================");

        $finish;

    end

endmodule
