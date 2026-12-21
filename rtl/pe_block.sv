module pe_block #(parameter W = 8,ACC_W=32)(
    input wire clk,
    input wire rst,
    input wire clr,
    input wire en,
    input wire signed [W-1:0] a,
    input wire signed [W-1:0] b,
    output reg signed [ACC_W-1:0] acc,
    output reg signed [W-1:0] at,bt
    
);

always @(posedge clk) begin

    if(rst|clr) begin
        acc <= {ACC_W{1'b0}};
        at <= {W{1'b0}};
        bt <= {W{1'b0}};
    end

    else if(en) begin
        acc <= acc + (a*b);
        at <= a;
        bt <= b;
    end

    else begin
        at <= a;
        bt <= b;
    end

    
end


endmodule