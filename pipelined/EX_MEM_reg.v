`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 21.07.2026 20:50:22
// Design Name: 
// Module Name: EX_MEM_reg
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module EX_MEM_reg(
    input clk,rst,
    
    
    
    input Reg_Write_in,
    input Mem_to_Reg_in,
    input Mem_Write_in,
    
    input [4:0] rt_in,
    input [31:0] alu_output_in,RD2_in,
    
    
    output reg Reg_Write_out,
    output reg Mem_to_Reg_out,
    output reg Mem_Write_out,
    output reg [4:0] rt_out,
    output reg [31:0] alu_output_out,RD2_out
    );
    always@(posedge clk)
    begin
        if(rst)
        begin
            Reg_Write_out <= 0;
            alu_output_out <= 32'b0;
            RD2_out <= 32'b0;
            
            rt_out <= 5'b0;
            
            Mem_to_Reg_out <= 0;
            Mem_Write_out <= 0;
        end
        else
        begin
            Reg_Write_out <= Reg_Write_in;
            alu_output_out <= alu_output_in;
            RD2_out <= RD2_in;
            
            rt_out <= rt_in;
            
            Mem_to_Reg_out <= Mem_to_Reg_in;
            Mem_Write_out <= Mem_Write_in;
        end
    end
endmodule
