`timescale 1ns / 1ps
module EX_MEM_reg(
    input clk,rst,
    input Reg_Write_in,
    input Mem_to_Reg_in,
    input Mem_Write_in,
    input [4:0] rt_in,
    input [31:0] alu_output_in,
    input [31:0] RD2_in,

    output reg Reg_Write_out,
    output reg Mem_to_Reg_out,
    output reg Mem_Write_out,
    output reg [4:0] rt_out,
    output reg [31:0] alu_output_out,
    output reg [31:0] RD2_out
    );
    always@(posedge clk)
    begin
        if(rst)
        begin
            Reg_Write_out <= 0;
            Mem_to_Reg_out <= 0;
            Mem_Write_out <= 0;
            rt_out <= 5'b0;
            alu_output_out <= 32'b0;
            RD2_out <= 32'b0;
        end
        else
        begin
            Reg_Write_out <= Reg_Write_in;
            Mem_to_Reg_out <= Mem_to_Reg_in;
            Mem_Write_out <= Mem_Write_in;
            rt_out <= rt_in;
            alu_output_out <= alu_output_in;
            RD2_out <= RD2_in;
        end
    end
endmodule
