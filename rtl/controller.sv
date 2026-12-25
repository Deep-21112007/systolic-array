module controller #(parameter W = 8, N=16,T=8 ,ACC_W = 32)(
    input wire signed [W-1:0] element_a[T-1:0],
    input wire signed [W-1:0] element_b[T-1:0],
    input rst,
    input start,
    input clk,
    output reg clr,
    output reg done,
    output reg busy,
    output reg read,
    output reg [T-1:0] a_0,
    output reg [T-1:0] b_0,
    output reg [$clog2(N*N)-1:0] element_addr_a[T-1:0],
    output reg [$clog2(N*N)-1:0] element_addr_b[T-1:0],
    output reg[T*T-1:0] enable,
    output reg signed [W-1:0] a_in[T-1:0],
    output reg signed [W-1:0] b_in[T-1:0],
    output wire [$clog2(N/T)-1:0] b_i,
    output wire [$clog2(N/T)-1:0] b_j
);

localparam [1:0] S0 = 2'b00,S1 = 2'b01,S2 = 2'b10,S3 = 2'b11;
reg [1:0] state = S0;

reg [$clog2(3*T-2)-1:0] counter = 0 ;
reg [$clog2(N/T)-1:0] bi = 0;
reg [$clog2(N/T)-1:0] bj = 0;
reg [$clog2(N/T)-1:0] bk = 0;




always_comb begin



    for (int r = 0; r < T; r = r+1) begin
        a_in[r] = 0;
        b_in[r] = 0;
        element_addr_a[r] =0;
        element_addr_b[r] = 0;
        a_0[r] = 0;
        b_0[r] = 0;
    end

    enable = 0;

    if (state == S1) begin

        for (int r = 0; r < T; r = r+1) begin
            if (counter >= r && counter-r < T) begin
                element_addr_a[r] = N*(bi*T + r) + (bk*T) + counter-r;
            end
            else begin
                a_0[r] = 1;
            end
        end

        for (int r = 0; r < T; r = r+1) begin
            if (counter >= r && counter-r < T) begin
                a_in[r] = element_a[r];
            end
        end

        for (int c = 0; c < T; c = c+1) begin
            if (counter >= c && counter-c < T) begin
                element_addr_b[c] = N*(bk*T +counter-c) + bj*T + c;
            end
            else begin
                b_0[c] = 1;
            end
        end

        for (int c = 0; c < T; c = c+1) begin
            if (counter >= c && counter-c < T) begin
                b_in[c] = element_b[c];
            end
        end

        for (int r = 0; r < T; r = r+1) begin
            for (int c = 0; c < T; c = c+1) begin
                if (counter >= r+c && counter <= r+c+T-1) begin
                    enable[T*r + c] = 1;
                end
            end
        end

    end

end


always @(posedge clk) begin

    if(rst) begin
        state <= S0;
        counter <= 0;
        done <=0 ;
        clr <=0 ;
        busy <=0;
        bi <= 0;
        bj <= 0;
        bk <= 0;
        read <= 0;
    end
    else   begin
         case(state)
            S0: begin
                if(start) begin 
                clr <= 1;
                busy <= 1;
                done <=0;
                bi <= 0;
                bj <= 0;
                bk <= 0;
                read<=0;
                end
            
                if(clr) begin
                    state <= S1;
                    clr<=0;
                end
            end
            
            S1: begin

                if(counter == 3*T-3) begin
                    counter <= 0 ;
                    if(bk==(N/T)-1) begin
                        state <= S2;
                        read <= 1;
                        bk <= 0 ;
                    end
                else begin
                    bk <= bk + 1;
                end

            end
            else counter <= counter + 1 ;
            end
            S2: begin 
                read <= 0;
                
                if(bi <= (N/T)-1 && bj < (N/T)-1) begin
                    bj <= bj + 1;
                    state <= S3 ;
                    clr <= 1;
                end
                else if(bi < (N/T)-1 && bj == (N/T)-1) begin
                    bi <= bi +1 ;
						  bj <= 0 ;
                    state <= S3;
                    clr <= 1;
                end
                else begin
                    done <= 1;
                    clr <= 0;
                    busy <= 0 ;
                    state <= S0;
                end
                
            end
            S3: begin
                clr <= 0;
                state <= S1;
            end
            default : state<=S0;

         endcase
    end


end

assign b_i = bi;
assign b_j = bj;



endmodule