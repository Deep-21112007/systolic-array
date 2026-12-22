module wrapper #(parameter N=2,W=8,ACC_W=32)(
    input wire clk,
    input wire rst,
    input wire wr_en,
    input wire wr_sel,
    input wire done,
    input wire busy,
    input wire [N-1:0] a_0,
    input wire [N-1:0] b_0,
    input wire signed [ACC_W-1:0] result[N*N-1:0],
    input wire [$clog2(N*N)-1:0] wr_addr ,
    input wire [$clog2(N*N)-1:0] element_addr_a[N-1:0],
    input wire [$clog2(N*N)-1:0] element_addr_b[N-1:0], 
    input wire signed [W-1:0] data,
    input wire [$clog2(N*N)-1:0] rd_addr,
    output reg signed [W-1:0] element_a[N-1:0],
    output reg signed [W-1:0] element_b[N-1:0],
    output reg signed [ACC_W-1:0] rd_data
);

reg signed [W-1:0] a_mem[N*N-1:0];
reg signed [W-1:0] b_mem[N*N-1:0];

always_comb begin
    for (int r=0 ; r<N ; r = r+1) begin
        element_a[r]=0;
        element_b[r]=0;
        if(a_0[r]==1) element_a[r] = 0 ;
        if(b_0[r]==1) element_b[r] = 0;
        if(a_0[r]==0) element_a[r] = a_mem[element_addr_a[r]];
        if(b_0[r]==0) element_b[r] = b_mem[element_addr_b[r]];
    end

    rd_data = result[rd_addr];

   
end

always @(posedge clk) begin
    if(rst) begin
        for(int i =0 ; i < N*N ; i = i+1) begin
            a_mem[i] <= 0;
            b_mem[i]<= 0;
        end
    end

    else if (busy ==0) begin

        if (wr_en ) begin
            if(wr_sel) begin
                b_mem[wr_addr] <= data;
            end
            else begin
                a_mem[wr_addr] <= data;
            end
        end
    end



end


endmodule