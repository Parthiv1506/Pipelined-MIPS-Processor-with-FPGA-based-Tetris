`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 21.07.2026 20:35:47
// Design Name: 
// Module Name: ID_EX_reg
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


module ID_EX_reg(
    input clk,rst,
    input flush,
    
    input [31:0] pc_in,RD1_in,RD2_in,sign_extend_in,
    
    input [4:0] src_1,src_2,
    input Reg_Write_in,
    input Mem_to_Reg_in,
    input Mem_Write_in,
    input Branch_in,
    input ALU_Src_in,
    input [1:0] ALUOp_in,
    
    input [4:0] rt_in,
    input [5:0] funct_in,
    output reg Reg_Write_out,
    output reg Mem_to_Reg_out,
    output reg Mem_Write_out,
    output reg Branch_out,
    output reg ALU_Src_out,
    output reg [1:0] ALUOp_out,
    output reg [5:0] funct_out,
    output reg [4:0] rt_out,
    output reg [4:0] src_1_out,src_2_out,
    
    output reg [31:0] pc_out,RD1_out,RD2_out,sign_extend_out
    );
    always@(posedge clk)
    begin
        if(rst || flush)
        begin
            Reg_Write_out <= 0;
            Mem_to_Reg_out <= 0;
            Mem_Write_out <= 0;
            Branch_out <= 0;
            ALU_Src_out <= 0;
            ALUOp_out <= 2'b0;
            funct_out <= 6'b0;
            rt_out <= 5'b0;
            
            pc_out <= 32'b0;
            RD1_out <= 32'b0;
            RD2_out <= 32'b0;
            sign_extend_out <= 32'b0;
            
            src_1_out <= 0;
            src_2_out <= 0;
        end
        else
        begin
            Reg_Write_out <= Reg_Write_in;
            Mem_to_Reg_out <= Mem_to_Reg_in;
            Mem_Write_out <= Mem_Write_in;
            Branch_out <= Branch_in;
            ALU_Src_out <= ALU_Src_in;
            ALUOp_out <= ALUOp_in;
            funct_out <= funct_in;
            rt_out <= rt_in;
            
            pc_out <= pc_in;
            RD1_out <= RD1_in;
            RD2_out <= RD2_in;
            sign_extend_out <= sign_extend_in;
            
             src_1_out <= src_1;
            src_2_out <= src_2;
        end
    end
endmodule