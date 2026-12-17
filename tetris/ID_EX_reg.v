`timescale 1ns / 1ps
module ID_EX_reg(
    input clk,rst,
    input flush,
    input Reg_Write_in,
    input Mem_to_Reg_in,
    input Mem_Write_in,
    input Branch_in,
    input [2:0] BranchType_in,
    input Link_in,
    input JumpReg_in,
    input ShiftOp_in,
    input Lui_in,
    input Ori_in,
    input Andi_in,
    input ALU_Src_in,
    input [1:0] ALUOp_in,

    input [4:0] rt_in,
    input [5:0] funct_in,
    input [4:0] shamt_in,
    input [31:0] pc_in,
    input [31:0] RD1_in,RD2_in,
    input [31:0] sign_extend_in,
    input [4:0] src_1,src_2,

    output reg Reg_Write_out,
    output reg Mem_to_Reg_out,
    output reg Mem_Write_out,
    output reg Branch_out,
    output reg [2:0] BranchType_out,
    output reg Link_out,
    output reg JumpReg_out,
    output reg ShiftOp_out,
    output reg Lui_out,
    output reg Ori_out,
    output reg Andi_out,
    output reg ALU_Src_out,
    output reg [1:0] ALUOp_out,
    output reg [5:0] funct_out,
    output reg [4:0] rt_out,
    output reg [4:0] shamt_out,
    output reg [4:0] src_1_out,src_2_out,
    output reg [31:0] pc_out,
    output reg [31:0] RD1_out,RD2_out,
    output reg [31:0] sign_extend_out
    );

    always@(posedge clk)
    begin
        if(rst || flush)
        begin
            Reg_Write_out <= 0;
            Mem_to_Reg_out <= 0;
            Mem_Write_out <= 0;
            Branch_out <= 0;
            BranchType_out <= 3'b0;
            Link_out <= 0;
            JumpReg_out <= 0;
            ShiftOp_out <= 0;
            Lui_out <= 0;
            Ori_out <= 0;
            Andi_out <= 0;
            ALU_Src_out <= 0;
            ALUOp_out <= 2'b0;
            funct_out <= 6'b0;
            rt_out <= 5'b0;
            shamt_out <= 5'b0;
            src_1_out <= 0;
            src_2_out <= 0;
            pc_out <= 32'b0;
            RD1_out <= 32'b0;
            RD2_out <= 32'b0;
            sign_extend_out <= 32'b0;
        end
        else
        begin
            Reg_Write_out <= Reg_Write_in;
            Mem_to_Reg_out <= Mem_to_Reg_in;
            Mem_Write_out <= Mem_Write_in;
            Branch_out <= Branch_in;
            BranchType_out <= BranchType_in;
            Link_out <= Link_in;
            JumpReg_out <= JumpReg_in;
            ShiftOp_out <= ShiftOp_in;
            Lui_out <= Lui_in;
            Ori_out <= Ori_in;
            Andi_out <= Andi_in;
            ALU_Src_out <= ALU_Src_in;
            ALUOp_out <= ALUOp_in;
            funct_out <= funct_in;
            rt_out <= rt_in;
            shamt_out <= shamt_in;
            src_1_out <= src_1;
            src_2_out <= src_2;
            pc_out <= pc_in;
            RD1_out <= RD1_in;
            RD2_out <= RD2_in;
            sign_extend_out <= sign_extend_in;
        end
    end
endmodule
