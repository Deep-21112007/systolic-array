
`timescale 1ns/1ps

module tb_top;

    parameter N = 2;
    parameter W = 8;
    parameter ACC_W = 32;

    localparam ADDR_W = $clog2(N*N);

    reg clk, rst, start;

    reg wr_en, wr_sel;
    reg [ADDR_W-1:0] wr_addr;
    reg signed [W-1:0] data;

    reg [ADDR_W-1:0] rd_addr;

    wire done;
    wire signed [ACC_W-1:0] rd_data;

    integer A_ref [0:N*N-1];
    integer B_ref [0:N*N-1];
    integer C_ref [0:N*N-1];

    integer i, j, k;
    integer errors;
    integer cycles;
    integer trial_count;

    // DUT
    top_module #(
        .N(N),
        .W(W),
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

    // Clock: 10 ns
    initial clk = 0;
    always #5 clk = ~clk;

    // Write one element into A or B memory
    // wr_sel = 0 : A memory
    // wr_sel = 1 : B memory

    task write_element(
        input integer sel,
        input integer addr,
        input integer value
    );
    begin
        wr_en   = 1;
        wr_sel  = sel;
        wr_addr = addr;
        data    = value;

        @(posedge clk);
        #1;

        wr_en = 0;
    end
    endtask

    // Load reference matrices into DUT

    task load_matrices;
    begin
        // Load A
        for (integer x = 0; x < N*N; x = x+1)
            write_element(0, x, A_ref[x]);

        // Load B
        for (integer x = 0; x < N*N; x = x+1)
            write_element(1, x, B_ref[x]);
    end
    endtask

    // Check all N*N output elements

    task check_results;
    begin
        for (integer x = 0; x < N*N; x = x+1) begin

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


    // One garbage-write test
    //
    // target_sel = 0 : corrupt one A element
    // target_sel = 1 : corrupt one B element

    task garbage_write_test(
        input integer target_sel,
        input integer target_addr
    );
    begin

        $display("\n----------------------------------");
        $display("Garbage test: sel=%0d addr=%0d",
                 target_sel, target_addr);
        $display("----------------------------------");

        // Restore original matrices before every test
        load_matrices();

        // Start computation
        @(negedge clk);
        start = 1;

        @(posedge clk);
        #1;
        start = 0;

        // Verify busy was asserted
        if (dut.busy !== 1'b1) begin
            $display("FAIL: Busy was not asserted!");
            errors = errors + 1;
        end
        else begin
            $display("PASS: Busy asserted");
        end

        // Immediately attempt one wrong write
        write_element(target_sel, target_addr, 37);

        $display("Garbage write attempted at address %0d",
                 target_addr);

        // Wait for computation completion
        cycles = 0;

        while ((done !== 1'b1) && (cycles < (3*N + 10))) begin
            @(negedge clk);
            cycles = cycles + 1;
        end

        if (done !== 1'b1) begin
            $display("FAIL: Computation timeout");
            errors = errors + 1;
        end
        else begin
            $display("PASS: Computation completed");

            // Check complete matrix multiplication result
            check_results();
        end

    end
    endtask


    // MAIN TEST

    initial begin

        rst = 1;
        start = 0;

        wr_en = 0;
        wr_sel = 0;
        wr_addr = 0;
        data = 0;

        rd_addr = 0;

        errors = 0;
        cycles = 0;
        trial_count = 0;


        // Generate reference matrices

        for (i = 0; i < N; i = i+1) begin
            for (j = 0; j < N; j = j+1) begin

                // Small nonzero signed-compatible values
                A_ref[N*i+j] = 1 + (i % 3);
                B_ref[N*i+j] = 1 + (j % 3);

            end
        end

        // Calculate expected C = A * B
        for (i = 0; i < N; i = i+1) begin
            for (j = 0; j < N; j = j+1) begin

                C_ref[N*i+j] = 0;

                for (k = 0; k < N; k = k+1) begin
                    C_ref[N*i+j] =
                        C_ref[N*i+j] +
                        A_ref[N*i+k] * B_ref[N*k+j];
                end

            end
        end


        // Display reference matrices
        $display("\n========== TEST CONFIGURATION ==========");
        $display("N = %0d", N);

        $display("\nMatrix A:");
        for (i = 0; i < N; i = i+1) begin
            for (j = 0; j < N; j = j+1)
                $write("%0d ", A_ref[N*i+j]);
            $display("");
        end

        $display("\nMatrix B:");
        for (i = 0; i < N; i = i+1) begin
            for (j = 0; j < N; j = j+1)
                $write("%0d ", B_ref[N*i+j]);
            $display("");
        end

        $display("\nExpected C:");
        for (i = 0; i < N; i = i+1) begin
            for (j = 0; j < N; j = j+1)
                $write("%0d ", C_ref[N*i+j]);
            $display("");
        end


        // Reset

        repeat (2) @(posedge clk);
        @(negedge clk);
        rst = 0;


        // Garbage-write test for every A element


        $display("\n========== TESTING A MEMORY ==========");

        for (i = 0; i < N*N; i = i+1) begin
            garbage_write_test(0, i);
            trial_count = trial_count + 1;
        end


        // Garbage-write test for every B element

        $display("\n========== TESTING B MEMORY ==========");

        for (i = 0; i < N*N; i = i+1) begin
            garbage_write_test(1, i);
            trial_count = trial_count + 1;
        end


        // Final report

        $display("\n======================================");
        $display("         FINAL TEST REPORT");
        $display("======================================");

        $display("Matrix size       : %0d x %0d", N, N);
        $display("Garbage test runs : %0d", trial_count);
        $display("Errors            : %0d", errors);

        if (errors == 0)
            $display("RESULT: ALL TESTS PASSED!");
        else
            $display("RESULT: TEST FAILED!");

        $display("======================================");

        $finish;

    end

endmodule
