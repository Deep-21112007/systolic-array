module array#(parameter N=2,W = 8,ACC_W=32)(
    input wire signed [W-1:0] a_in[N-1:0],
    input wire signed [W-1:0] b_in[N-1:0],
    input wire [N*N-1:0] enable,
    input wire clk,
    input wire rst,
    input wire clr,
    output wire signed [ACC_W-1:0] result[N*N-1:0]
);

wire signed [W-1:0] P [N*N-1:0];
wire signed [W-1:0] Q [N*N-1:0];
wire signed [W-1:0] R[N-1:0];
wire signed [W-1:0] S[N-1:0];

genvar i;
generate
    for (i=0;i<N;i = i+1) begin : ASSIGN_1
        assign  P[i*N] = a_in[i];
        assign  Q[i] = b_in[i];

    end

endgenerate

genvar r, c;
generate
    for (r = 0; r < N; r = r + 1) begin : row_loop
        for (c = 0; c < N; c = c + 1) begin : col_loop
            if(r!=N-1 && c!=N-1) begin
                pe_block #(.W(W), .ACC_W(ACC_W))u_cell(
                    .clk(clk),
                    .rst(rst),
                    .clr(clr),
                    .en(enable[N*r + c]),
                    .a(P[N*r + c]),
                    .b(Q[N*r + c]),
                    .acc(result[N*r + c]),
                    .at(P[N*r + c+1]),
                    .bt(Q[N*r + c+N])

                );
            end

            else if(r == N-1 && c != N-1) begin
                pe_block  #(.W(W), .ACC_W(ACC_W))u_cell(
                    .clk(clk),
                    .rst(rst),
                    .clr(clr),
                    .en(enable[N*r + c]),
                    .a(P[N*r + c]),
                    .b(Q[N*r + c]),
                    .acc(result[N*r + c]),
                    .at(P[N*r + c+1]),
                    .bt(R[c])

                );
            end

             else if(r != N-1 && c == N-1) begin
                pe_block  #(.W(W), .ACC_W(ACC_W))u_cell(
                    .clk(clk),
                    .rst(rst),
                    .clr(clr),
                    .en(enable[N*r + c]),
                    .a(P[N*r + c]),
                    .b(Q[N*r + c]),
                    .acc(result[N*r + c]),
                    .at(S[r]),
                    .bt(Q[N*r + c+N])

                );
            end

            else begin

                pe_block #(.W(W), .ACC_W(ACC_W))u_cell(
                    .clk(clk),
                    .rst(rst),
                    .clr(clr),
                    .en(enable[N*r + c]),
                    .a(P[N*r + c]),
                    .b(Q[N*r + c]),
                    .acc(result[N*r + c]),
                    .at(S[r]),
                    .bt(R[c])

                );

            end

        end
    end
endgenerate

endmodule




