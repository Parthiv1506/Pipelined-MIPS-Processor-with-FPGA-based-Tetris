`timescale 1ns / 1ps
module MEM_WB_reg(
    input clk,rst,
    input Reg_Write_in,
    input Mem_to_Reg_in,
    input [4:0] rt_in,
    input [31:0] alu_output_in,
    input [31:0] RD_mem_in,

    output reg Reg_Write_out,
    output reg Mem_to_Reg_out,
    output reg [4:0] rt_out,
    output reg [31:0] alu_output_out,
    output reg [31:0] RD_mem_out
    );
    always@(posedge clk)
    begin
        if(rst)
        begin
            Reg_Write_out <= 0;
            Mem_to_Reg_out <= 0;
            alu_output_out <= 32'b0;
            RD_mem_out <= 32'b0;
            rt_out <= 5'b0;
        end
        else
        begin
            Reg_Write_out <= Reg_Write_in;
            Mem_to_Reg_out <= Mem_to_Reg_in;
            alu_output_out <= alu_output_in;
            RD_mem_out <= RD_mem_in;
            rt_out <= rt_in;
        end
    end
endmodule
