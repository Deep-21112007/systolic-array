module array#(parameter T=8,W = 8,ACC_W=32)(
    input wire signed [W-1:0] a_in[T-1:0],
    input wire signed [W-1:0] b_in[T-1:0],
    input wire [T*T-1:0] enable,
    input wire clk,
    input wire rst,
    input wire clr,
    output wire signed [ACC_W-1:0] result[T*T-1:0]
);

wire signed [W-1:0] P [T*T-1:0];
wire signed [W-1:0] Q [T*T-1:0];
wire signed [W-1:0] R[T-1:0];
wire signed [W-1:0] S[T-1:0];

genvar i;
generate
    for (i=0;i<T;i = i+1) begin : ASSIGN_1
        assign  P[i*T] = a_in[i];
        assign  Q[i] = b_in[i];

    end

endgenerate

genvar r, c;
generate
    for (r = 0; r < T; r = r + 1) begin : row_loop
        for (c = 0; c < T; c = c + 1) begin : col_loop
            if(r!=T-1 && c!=T-1) begin
                pe_block #(.W(W), .ACC_W(ACC_W))u_cell(
                    .clk(clk),
                    .rst(rst),
                    .clr(clr),
                    .en(enable[T*r + c]),
                    .a(P[T*r + c]),
                    .b(Q[T*r + c]),
                    .acc(result[T*r + c]),
                    .at(P[T*r + c+1]),
                    .bt(Q[T*r + c+T])

                );
            end

            else if(r == T-1 && c != T-1) begin
                pe_block  #(.W(W), .ACC_W(ACC_W))u_cell(
                    .clk(clk),
                    .rst(rst),
                    .clr(clr),
                    .en(enable[T*r + c]),
                    .a(P[T*r + c]),
                    .b(Q[T*r + c]),
                    .acc(result[T*r + c]),
                    .at(P[T*r + c+1]),
                    .bt(R[c])

                );
            end

             else if(r != T-1 && c == T-1) begin
                pe_block  #(.W(W), .ACC_W(ACC_W))u_cell(
                    .clk(clk),
                    .rst(rst),
                    .clr(clr),
                    .en(enable[T*r + c]),
                    .a(P[T*r + c]),
                    .b(Q[T*r + c]),
                    .acc(result[T*r + c]),
                    .at(S[r]),
                    .bt(Q[T*r + c+T])

                );
            end

            else begin

                pe_block #(.W(W), .ACC_W(ACC_W))u_cell(
                    .clk(clk),
                    .rst(rst),
                    .clr(clr),
                    .en(enable[T*r + c]),
                    .a(P[T*r + c]),
                    .b(Q[T*r + c]),
                    .acc(result[T*r + c]),
                    .at(S[r]),
                    .bt(R[c])

                );

            end

        end
    end
endgenerate

endmodule




