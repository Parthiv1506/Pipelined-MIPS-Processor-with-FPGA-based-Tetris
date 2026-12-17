`timescale 1ns / 1ps
module IF_ID_reg(
    input clk,rst,
    input stall,
    input flush,
    input [31:0] pc_in,RD_in,
    output reg [31:0] pc_out,RD_out
    );
    always@(posedge clk)
    begin
        if(rst || flush)
        begin
            pc_out <= 32'b0;
            RD_out <= 32'b0;
        end
        else if(stall)
        begin
            pc_out <= pc_out;
            RD_out <= RD_out;
        end
        else
        begin
            pc_out <= pc_in;
            RD_out <= RD_in;
        end
    end
endmodule
