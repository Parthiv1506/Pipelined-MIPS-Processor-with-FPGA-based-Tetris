`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 19.07.2026 20:15:47
// Design Name: 
// Module Name: core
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


module core#(
    parameter MEM_FILE=""
    )(
    input clk,rst
    );
    wire [31:0]pc ;
    reg [31:0] A;
    wire [31:0] RD;
    wire [4:0] A1,A2,A3;
    wire [31:0] WD3,RD1,RD2;
    wire RegDst;
    
    wire [31:0] srcA,srcB,alu_out;
    wire [2:0] alu_control; 
    wire branch_out,ALUSrc,RegWrite ;
    
    wire [31:0] A_mem,WD_mem,RD_mem;
    wire MemWrite, MemToReg ; 
    wire jump;
    wire [31:0] Branch_pc;
    wire Branch ;
    
    wire[1:0] ALUOp;
    
    instruction_memory #(.MEM_FILE(MEM_FILE)) inst_mem(.clk(clk),.rst(rst),.A(A),.RD(RD));
    
    register_file reg_file(.clk(clk),.rst(rst),.write_enable(RegWrite),.A1(A1),.A2(A2),.A3(A3),.WD(WD3),.RD1(RD1),.RD2(RD2));
    assign A1 = RD[25:21];
    assign A2 = RD[20:16];
    assign A3 = RegDst ? RD[15:11] : RD[20:16] ;
    
    ALU alu(.SrcA(srcA),.SrcB(srcB),.ALU_Control(alu_control),.OUT(alu_out),.branch_out(branch_out));
    assign srcA = RD1;
    assign srcB = ALUSrc ? {{16{RD[15]}}, RD[15:0]}: RD2; //sign extend
    
    ALU_Control_Unit alu_ctrl(.ALUOp(ALUOp),.funct(RD[5:0]),.ALU_Control(alu_control));
    op_decoder control_unit(.RF_instruction(RD),.jump(jump),.Mem_to_Reg(MemToReg),.Mem_Write(MemWrite),.Branch(Branch),.ALU_Src(ALUSrc),.Reg_Dst(RegDst),.Reg_Write(RegWrite),.ALUOp(ALUOp));
    
    data_memory data_mem(.clk(clk),.rst(rst),.write_enable(MemWrite),.A(A_mem),.WD(WD_mem),.RD(RD_mem));
    assign A_mem = alu_out;
    assign WD_mem = RD2;
    
    assign WD3 = MemToReg ? RD_mem : alu_out;
    
    // NOTE: branch/jump targets are computed from A (the current, registered PC
    // that was used to fetch this instruction), NOT from the "pc" wire below.
    // The original code fed "pc" back into its own definition of Branch_pc,
    // which is a combinational loop (pc depends on Branch_pc depends on pc).
    assign Branch_pc = (branch_out & Branch) ? (({{16{RD[15]}}, RD[15:0]}<<2) + A + 32'd4)
                                              : (A + 32'd4);
    assign pc = jump ? {A[31:28],RD[25:0],2'b00} : Branch_pc ;
    
    always@(posedge clk)
    begin
        if(rst)
            A <= 32'b0;
        else
            begin
                A <= pc;
                
            end
    end
endmodule