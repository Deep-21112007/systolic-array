module top_module #(parameter W=8,N=16,ACC_W=32)(
    input wire signed [W-1:0] a[N*N-1:0],
    input wire signed [W-1:0] b[N*N-1:0],
    input wire clk,
    input wire rst,
    input wire start,
    output wire done,
    output wire signed [ACC_W-1:0] result[N*N-1:0]
);

wire clr;
wire[N*N-1:0] enable;
wire signed [W-1:0] a_in[N-1:0];
wire signed [W-1:0] b_in[N-1:0];

controller #(.W(W),.N(N),.ACC_W(ACC_W)) cc(
    .a(a),
    .b(b),
    .rst(rst),
    .start(start),
    .clk(clk),
    .clr(clr),
    .done(done),
    .enable(enable),
    .a_in(a_in),
    .b_in(b_in)
);

array #(.N(N),.W(W),.ACC_W(ACC_W)) arr(
    .a_in(a_in),
    .b_in(b_in),
    .enable(enable),
    .clk(clk),
    .rst(rst),
    .clr(clr),
    .result(result)
);

endmodule