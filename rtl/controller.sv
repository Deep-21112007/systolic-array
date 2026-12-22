module controller #(parameter W = 8, N=2 ,ACC_W = 32)(
    input wire signed [W-1:0] element_a[N-1:0],
    input wire signed [W-1:0] element_b[N-1:0],
    input rst,
    input start,
    input clk,
    output reg clr,
    output reg done,
    output reg busy,
    output reg [N-1:0] a_0,
    output reg [N-1:0] b_0,
    output reg [$clog2(N*N)-1:0] element_addr_a[N-1:0],
    output reg [$clog2(N*N)-1:0] element_addr_b[N-1:0],
    output reg[N*N-1:0] enable,
    output reg signed [W-1:0] a_in[N-1:0],
    output reg signed [W-1:0] b_in[N-1:0]
);

localparam [1:0] S0 = 2'b00,S1 = 2'b01,S2 = 2'b10;
reg [1:0] state = S0;

reg [$clog2(3*N-2)-1:0] counter = 0 ;




always_comb begin



    for (int r = 0; r < N; r = r+1) begin
        a_in[r] = 0;
        b_in[r] = 0;
        element_addr_a[r] =0;
        element_addr_b[r] = 0;
        a_0[r] = 0;
        b_0[r] = 0;
    end

    enable = 0;

    if (state == S1) begin

        for (int r = 0; r < N; r = r+1) begin
            if (counter >= r && counter-r < N) begin
                element_addr_a[r] = N*r + counter-r;
            end
            else begin
                a_0[r] = 1;
            end
        end

        for (int r = 0; r < N; r = r+1) begin
            if (counter >= r && counter-r < N) begin
                a_in[r] = element_a[r];
            end
        end

        for (int c = 0; c < N; c = c+1) begin
            if (counter >= c && counter-c < N) begin
                element_addr_b[c] = N*(counter-c) + c;
            end
            else begin
                b_0[c] = 1;
            end
        end

        for (int c = 0; c < N; c = c+1) begin
            if (counter >= c && counter-c < N) begin
                b_in[c] = element_b[c];
            end
        end

        for (int r = 0; r < N; r = r+1) begin
            for (int c = 0; c < N; c = c+1) begin
                if (counter >= r+c && counter <= r+c+N-1) begin
                    enable[N*r + c] = 1;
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
    end
    else   begin
         case(state)
            S0: begin
                if(start) begin 
                clr <= 1;
                busy <= 1;
                done <=0;
                end
            
                if(clr) begin
                    state <= S1;
                    clr<=0;
                end
            end
            
            S1: if(counter == 3*N-3) begin
                state <= S2;
                done <= 1;
                busy <= 0;
                counter<=0;
            end
            else counter <= counter + 1 ;
            S2: begin 
                state <=S0;
            end
            default : state<=S0;

         endcase
    end


end



endmodule