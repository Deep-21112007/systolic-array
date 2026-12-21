
`timescale 1ns/1ps

module pe_tb;

    parameter W = 8;
    parameter ACC_W = 32;

    reg clk;
    reg en;
    reg rst;

    reg signed [W-1:0] a;
    reg signed [W-1:0] b;

    wire signed [ACC_W-1:0] acc;
    wire signed [W-1:0] at;
    wire signed [W-1:0] bt;

    pe_block #(.W(W), .ACC_W(ACC_W)) dut (
        .clk(clk),
        .rst(rst),
        .en(en),
        .a(a),
        .b(b),
        .acc(acc),
        .at(at),
        .bt(bt)
    );

    initial clk = 0;
    always #5 clk = ~clk;

    initial begin

        $monitor("Time=%0t | rst=%b en=%b | a=%0d b=%0d | at=%0d bt=%0d | acc=%0d",
                  $time, rst, en, a, b, at, bt, acc);

        rst = 1;
        en = 0;
        a = 0;
        b = 0;

        #15;
        rst = 0;

        @(negedge clk);
        en = 1;
        a = 8'sd3;
        b = 8'sd4;

        @(negedge clk);
        en = 1;
        a = -8'sd2;
        b = 8'sd5;

        @(negedge clk);
        en = 0;
        a = 8'sd6;
        b = 8'sd7;
      
       @(negedge clk);
        rst=1;
      

        #20;
        $finish;

    end

endmodule
