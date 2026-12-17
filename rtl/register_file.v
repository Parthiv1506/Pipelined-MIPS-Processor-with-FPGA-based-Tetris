module register_file(
    input clk,rst,write_enable,
    input [4:0] A1,A2,A3,
    input [31:0] WD,
    output [31:0] RD1,RD2
);

reg [31:0] reg_bank [0:31];
integer i;

// synchronous write
always @(posedge clk)
begin
    if(rst)
    begin
        for(i=0;i<32;i=i+1)
            reg_bank[i] <= 32'b0;
    end
    else if(write_enable && (A3 != 5'd0))
    begin
        reg_bank[A3] <= WD;
    end
end

// asynchronous read
assign RD1 = reg_bank[A1];
assign RD2 = reg_bank[A2];

endmodule