`timescale 1ns/1ps

module tb_top;

    parameter N     = 16;
    parameter T     = 8;
    parameter W     = 8;
    parameter ACC_W = 32;
    parameter NUM_RANDOM_RUNS = 5;

    localparam ADDR_W = $clog2(N*N);
    localparam NT     = N/T;
    localparam MAX_CYCLES = 4*NT*NT*NT*(3*T) + 400;   // generous timeout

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

    integer errors;
    integer total_runs;
    integer cycles;
    integer seed_dummy;

    top_module #(.W(W), .N(N), .T(T), .ACC_W(ACC_W)) dut (
        .wr_en(wr_en), .wr_sel(wr_sel), .wr_addr(wr_addr), .data(data),
        .rd_addr(rd_addr), .clk(clk), .rst(rst), .start(start),
        .done(done), .rd_data(rd_data)
    );

    initial clk = 0;
    always #5 clk = ~clk;

    // ------------------------------------------------------------------
    // Helpers
    // ------------------------------------------------------------------
    function integer rand_signed8;            // uniform in [-128, 127]
        input integer dummy;
        begin
            rand_signed8 = $urandom_range(0, 255) - 128;
        end
    endfunction

    task compute_expected;
        integer r, c, k;
        begin
            for (r = 0; r < N; r = r + 1)
                for (c = 0; c < N; c = c + 1) begin
                    C_ref[N*r + c] = 0;
                    for (k = 0; k < N; k = k + 1)
                        C_ref[N*r + c] = C_ref[N*r + c] + A_ref[N*r + k] * B_ref[N*k + c];
                end
        end
    endtask

    // Write every element of A then B, one per clock (driven on falling edge)
    task load_matrices;
        integer x;
        begin
            for (x = 0; x < N*N; x = x + 1) begin
                @(negedge clk);
                wr_en = 1; wr_sel = 0; wr_addr = x; data = A_ref[x];
            end
            for (x = 0; x < N*N; x = x + 1) begin
                @(negedge clk);
                wr_en = 1; wr_sel = 1; wr_addr = x; data = B_ref[x];
            end
            @(negedge clk);
            wr_en = 0;
        end
    endtask

    // Pulse start for one clock and check the handshake
    task pulse_start;
        begin
            @(negedge clk); start = 1;
            @(negedge clk); start = 0;
            if (dut.busy !== 1'b1) begin
                $display("  FAIL: busy not high right after start");
                errors = errors + 1;
            end
            if (done !== 1'b0) begin
                $display("  FAIL: done not low right after start");
                errors = errors + 1;
            end
        end
    endtask

    // Compare the whole result matrix, reading in the cycle done is first seen
    task check_all(input integer run_id);
        integer x, bad;
        begin
            bad = 0;
            for (x = 0; x < N*N; x = x + 1) begin
                rd_addr = x;
                #1;
                if (rd_data !== C_ref[x]) begin
                    bad = bad + 1;
                    errors = errors + 1;
                    if (bad <= 5)
                        $display("  FAIL run %0d: C[%0d][%0d] got %0d expected %0d",
                                 run_id, x/N, x%N, rd_data, C_ref[x]);
                end
            end
            if (bad == 0) $display("  PASS run %0d (%0d cycles from start)", run_id, cycles);
            else          $display("  run %0d: %0d wrong elements", run_id, bad);
        end
    endtask

    // One full run: load, start, (optionally spam garbage writes), wait, check
    task run_once(input integer run_id, input integer garbage);
        begin
            compute_expected;
            load_matrices;
            pulse_start;
            cycles = 0;
            while (done !== 1'b1 && cycles < MAX_CYCLES) begin
                if (garbage) begin
                    wr_en   = 1;
                    wr_sel  = $urandom_range(0, 1);
                    wr_addr = $urandom_range(0, N*N-1);
                    data    = rand_signed8(0);
                end
                @(negedge clk);
                cycles = cycles + 1;
            end
            wr_en = 0;
            total_runs = total_runs + 1;
            if (done !== 1'b1) begin
                $display("  FAIL run %0d: timeout (done never rose)", run_id);
                errors = errors + 1;
            end
            else check_all(run_id);
        end
    endtask

    // ------------------------------------------------------------------
    // Test sequence
    // ------------------------------------------------------------------
    integer i, t;

    initial begin
        errors = 0; total_runs = 0; cycles = 0;
        rst = 1; start = 0; wr_en = 0; wr_sel = 0; wr_addr = 0; data = 0; rd_addr = 0;

        $display("\n=== tb_top: N=%0d T=%0d (tiles per side = %0d) ===", N, T, NT);
        $display("Expected cycles ~ (N/T)^3*(3T-2) + 2*(N/T)^2 = %0d",
                 NT*NT*NT*(3*T-2) + 2*NT*NT);

        repeat (3) @(negedge clk);
        rst = 0;
        repeat (2) @(negedge clk);

        // 1. identity: C must equal B
        $display("\n[1] Identity matrix times random B");
        for (i = 0; i < N*N; i = i + 1) begin
            A_ref[i] = ((i / N) == (i % N)) ? 1 : 0;
            B_ref[i] = rand_signed8(0);
        end
        run_once(1, 0);

        // 2. extreme values
        $display("\n[2] Extreme values");
        for (i = 0; i < N*N; i = i + 1) begin A_ref[i] = -128; B_ref[i] = -128; end
        run_once(2, 0);
        for (i = 0; i < N*N; i = i + 1) begin A_ref[i] = -128; B_ref[i] = 127; end
        run_once(3, 0);

        // 3. random, back to back, no reset
        $display("\n[3] %0d random runs, no reset in between", NUM_RANDOM_RUNS);
        for (t = 0; t < NUM_RANDOM_RUNS; t = t + 1) begin
            for (i = 0; i < N*N; i = i + 1) begin
                A_ref[i] = rand_signed8(0);
                B_ref[i] = rand_signed8(0);
            end
            run_once(10 + t, 0);
        end

        // 4. garbage writes during the whole run must be ignored
        $display("\n[4] Garbage writes on every cycle of the run (must be ignored)");
        for (t = 0; t < 3; t = t + 1) begin
            for (i = 0; i < N*N; i = i + 1) begin
                A_ref[i] = rand_signed8(0);
                B_ref[i] = rand_signed8(0);
            end
            run_once(20 + t, 1);
        end

        // 5. normal run again after the garbage runs (memories must be loadable)
        $display("\n[5] Normal run after the garbage runs");
        for (i = 0; i < N*N; i = i + 1) begin
            A_ref[i] = rand_signed8(0);
            B_ref[i] = rand_signed8(0);
        end
        run_once(30, 0);

        $display("\n==========================================");
        $display(" Matrix %0dx%0d on %0dx%0d array | runs: %0d | errors: %0d",
                 N, N, T, T, total_runs, errors);
        if (errors == 0) $display(" RESULT: ALL TESTS PASSED");
        else             $display(" RESULT: TEST FAILED");
        $display("==========================================\n");
        $finish;
    end

endmodule