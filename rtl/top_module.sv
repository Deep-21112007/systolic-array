module top_module #(parameter W=8,N=16,ACC_W=32)(
    input wire wr_en,
    input wire wr_sel,
    input wire [$clog2(N*N)-1:0] wr_addr ,
    input wire signed [W-1:0] data,
    input wire [$clog2(N*N)-1:0] rd_addr,
    input wire clk,
    input wire rst,
    input wire start,
    output wire done,
    output wire signed [ACC_W-1:0] rd_data
);

wire clr;
wire busy;
wire[N*N-1:0] enable;
wire [N-1:0] a_0;
wire [N-1:0] b_0;
wire [$clog2(N*N)-1:0] element_addr_a[N-1:0];
wire [$clog2(N*N)-1:0] element_addr_b[N-1:0];
wire signed [W-1:0] element_a[N-1:0];
wire signed [W-1:0] element_b[N-1:0];
wire signed [W-1:0] a_in[N-1:0];
wire signed [W-1:0] b_in[N-1:0];
wire signed [ACC_W-1:0] result[N*N-1:0];

wrapper #(.N(N),.W(W),.ACC_W(ACC_W)) wrr(
    .clk(clk),
    .rst(rst),
    .wr_en(wr_en),
    .wr_sel(wr_sel),
    .done(done),
    .busy(busy),
    .a_0(a_0),
    .b_0(b_0),
    .result(result),
    .wr_addr(wr_addr),
    .element_addr_a(element_addr_a),
    .element_addr_b(element_addr_b),
    .data(data),
    .rd_addr(rd_addr),
    .element_a(element_a),
    .element_b(element_b),
    .rd_data(rd_data)
);

controller #(.W(W),.N(N),.ACC_W(ACC_W)) cc(
    .element_a(element_a),
    .element_b(element_b),
    .rst(rst),
    .start(start),
    .clk(clk),
    .clr(clr),
    .done(done),
    .busy(busy),
    .a_0(a_0),
    .b_0(b_0),
    .element_addr_a(element_addr_a),
    .element_addr_b(element_addr_b),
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