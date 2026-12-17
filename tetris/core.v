`timescale 1ns / 1ps
module core_pipe#(
    parameter MEM_FILE="",
    parameter DATA_MEM_FILE=""
    )(
    input clk,rst,
    input [7:0] buttons_raw,
    input [7:0] vga_addr,
    output [31:0] vga_rdata,

    input [7:0] screen_addr,
    output [31:0] screen_rdata
    );
    wire [31:0]pc ;
    reg [31:0] A;
    wire [31:0] RD;
    wire [4:0] A1,A2,A3;
    wire [31:0] WD3,RD1,RD2;
    wire RegDst;

    wire [31:0] srcA,srcB,alu_out,srcA_mux,srcB_mux;
    wire [2:0] alu_control;
    wire branch_out,ALUSrc,RegWrite ;

    wire [31:0] A_mem,WD_mem,RD_mem;
    wire MemWrite, MemToReg ;
    wire jump, Link, JumpReg, ShiftOp, Lui, Ori, Andi;
    wire [31:0] Branch_pc;
    wire Branch;
    wire [2:0] BranchType;

    wire[1:0] ALUOp;

    wire [31:0] pc_pipe1,RD_pipe;

    wire Reg_Write_pipe1, Mem_to_Reg_pipe1, Mem_Write_pipe1, Branch_pipe, ALU_Src_pipe;
    wire Link_pipe, JumpReg_pipe, ShiftOp_pipe, Lui_pipe, Ori_pipe, Andi_pipe;
    wire [2:0] BranchType_pipe;
    wire [1:0] ALUOp_pipe;
    wire [4:0] rt_pipe1,src_1_pipe1,src_2_pipe1,shamt_pipe;
    wire [31:0] pc_pipe2,RD1_pipe,RD2_pipe1,sign_extend_pipe;
    wire [5:0] funct_pipe;

    wire Reg_Write_pipe2, Mem_to_Reg_pipe2, Mem_Write_pipe2;
    wire [4:0] rt_pipe2;
    wire [31:0] alu_output_pipe1,RD2_pipe2;

    wire Reg_Write_pipe3,Mem_to_Reg_pipe3;
    wire [4:0] rt_pipe3;
    wire [31:0] alu_output_pipe2,RD_mem_pipe;

    wire load_use_stall;
    wire branch_taken, JumpReg_taken;
    wire if_id_stall, if_id_flush, id_ex_flush, pc_stall;

    instruction_memory #(.MEM_FILE(MEM_FILE)) inst_mem(.clk(clk),.rst(rst),.A(A),.RD(RD));

    IF_ID_reg if_id_reg(.clk(clk),.rst(rst),.stall(if_id_stall),.flush(if_id_flush),.pc_in(A+32'd4),.RD_in(RD),.pc_out(pc_pipe1),.RD_out(RD_pipe));

    op_decoder control_unit(.RF_instruction(RD_pipe),.jump(jump),.Link(Link),.JumpReg(JumpReg),.ShiftOp(ShiftOp),.Lui(Lui),.Ori(Ori),.Andi(Andi),.Mem_to_Reg(MemToReg),.Mem_Write(MemWrite),.Branch(Branch),.BranchType(BranchType),.ALU_Src(ALUSrc),.Reg_Dst(RegDst),.Reg_Write(RegWrite),.ALUOp(ALUOp));

    register_file reg_file(.clk(clk),.rst(rst),.write_enable(Reg_Write_pipe3),.A1(A1),.A2(A2),.A3(rt_pipe3),.WD(WD3),.RD1(RD1),.RD2(RD2));
    assign A1 = RD_pipe[25:21];
    assign A2 = RD_pipe[20:16];
    assign A3 = Link ? 5'd31 : (RegDst ? RD_pipe[15:11] : RD_pipe[20:16]);

    hazard_detection_unit hazard_unit(.Mem_to_Reg_pipe1(Mem_to_Reg_pipe1),.rt_pipe1(rt_pipe1),.A1(A1),.A2(A2),.load_use_stall(load_use_stall));

    wire is_negative = srcA_mux[31];
    wire is_zero_a   = (srcA_mux == 32'b0);
    wire branch_cond =
        (BranchType_pipe == 3'b000) ? branch_out :
        (BranchType_pipe == 3'b001) ? ~branch_out :
        (BranchType_pipe == 3'b010) ? is_negative :
        (BranchType_pipe == 3'b011) ? ~is_negative :
        (BranchType_pipe == 3'b100) ? (~is_negative & ~is_zero_a) :
        1'b0;
    assign branch_taken = Branch_pipe & branch_cond;
    assign JumpReg_taken = JumpReg_pipe;

    assign pc_stall    = load_use_stall;
    assign if_id_stall = load_use_stall;
    assign if_id_flush = branch_taken | JumpReg_taken | jump;
    assign id_ex_flush = branch_taken | JumpReg_taken | load_use_stall;

    wire [31:0] RD1_id_fwd = (Reg_Write_pipe3 && (rt_pipe3 != 5'd0) && (rt_pipe3 == A1)) ? WD3 : RD1;
    wire [31:0] RD2_id_fwd = (Reg_Write_pipe3 && (rt_pipe3 != 5'd0) && (rt_pipe3 == A2)) ? WD3 : RD2;

    ID_EX_reg id_ex_reg (.clk(clk),.rst(rst),.flush(id_ex_flush),.Reg_Write_in(RegWrite),.Mem_to_Reg_in(MemToReg),.Mem_Write_in(MemWrite),.Branch_in(Branch),.BranchType_in(BranchType),.Link_in(Link),.JumpReg_in(JumpReg),.ShiftOp_in(ShiftOp),.Lui_in(Lui),.Ori_in(Ori),.Andi_in(Andi),.ALU_Src_in(ALUSrc),.ALUOp_in(ALUOp),.rt_in(A3),.funct_in(RD_pipe[5:0]),.shamt_in(RD_pipe[10:6]),.pc_in(pc_pipe1),.RD1_in(RD1_id_fwd),.RD2_in(RD2_id_fwd),.sign_extend_in({{16{RD_pipe[15]}}, RD_pipe[15:0]}),.src_1(A1),.src_2(A2),
    .Reg_Write_out(Reg_Write_pipe1),.Mem_to_Reg_out(Mem_to_Reg_pipe1),.Mem_Write_out(Mem_Write_pipe1),.Branch_out(Branch_pipe),.BranchType_out(BranchType_pipe),.Link_out(Link_pipe),.JumpReg_out(JumpReg_pipe),.ShiftOp_out(ShiftOp_pipe),.Lui_out(Lui_pipe),.Ori_out(Ori_pipe),.Andi_out(Andi_pipe),.ALU_Src_out(ALU_Src_pipe),.ALUOp_out(ALUOp_pipe),.rt_out(rt_pipe1),.funct_out(funct_pipe),.shamt_out(shamt_pipe),.pc_out(pc_pipe2),.RD1_out(RD1_pipe),.RD2_out(RD2_pipe1),.sign_extend_out(sign_extend_pipe),.src_1_out(src_1_pipe1),.src_2_out(src_2_pipe1));

    wire forward_A_fwd1,forward_B_fwd1,forward_A_fwd2,forward_B_fwd2;
    forwarding_unit fwd(.src_1(src_1_pipe1),.src_2(src_2_pipe1),.dest_fwd1(rt_pipe2),.dest_fwd2(rt_pipe3),.reg_write_fwd1(Reg_Write_pipe2),.reg_write_fwd2(Reg_Write_pipe3),.forward_A_fwd1(forward_A_fwd1),.forward_B_fwd1(forward_B_fwd1),.forward_A_fwd2(forward_A_fwd2),.forward_B_fwd2(forward_B_fwd2));

    assign srcA_mux = forward_A_fwd1 ? alu_output_pipe1 : (forward_A_fwd2 ? WD3 : RD1_pipe);
    wire [31:0] RD2_fwd = forward_B_fwd1 ? alu_output_pipe1 : (forward_B_fwd2 ? WD3 : RD2_pipe1);
    assign srcB_mux = ALU_Src_pipe ? sign_extend_pipe : RD2_fwd;

    wire [31:0] alu_srcA = ShiftOp_pipe ? RD2_fwd : srcA_mux;
    wire [31:0] alu_srcB = ShiftOp_pipe ? {27'b0, shamt_pipe} : srcB_mux;

    // ALU instantiated AFTER alu_srcA/alu_srcB are declared above - some
    // older simulators (this was reproducing on Vivado 2019.2's XSim) mis-
    // elaborate a continuous-assignment wire that's forward-referenced
    // inside a port connection textually earlier in the file, leaving the
    // port permanently undriven ('z') even though the assignment is legal
    // per the LRM and Icarus handles it fine. Reordering removes the
    // forward reference entirely so it can't matter which tool is used.
    ALU alu(.SrcA(alu_srcA),.SrcB(alu_srcB),.ALU_Control(alu_control),.OUT(alu_out),.branch_out(branch_out));

    ALU_Control_Unit alu_ctrl(.ALUOp(ALUOp_pipe),.funct(funct_pipe),.ALU_Control(alu_control));

    assign Branch_pc = branch_taken ? ((sign_extend_pipe << 2) + pc_pipe2): (A + 32'd4);

    wire [31:0] alu_out_final = Link_pipe ? pc_pipe2 :
                                 Lui_pipe  ? {sign_extend_pipe[15:0], 16'b0} :
                                 Ori_pipe  ? (srcA_mux | {16'b0, sign_extend_pipe[15:0]}) :
                                 Andi_pipe ? (srcA_mux & {16'b0, sign_extend_pipe[15:0]}) :
                                 alu_out;

    EX_MEM_reg ex_mem_reg(.clk(clk),.rst(rst),.Reg_Write_in(Reg_Write_pipe1),.Mem_to_Reg_in(Mem_to_Reg_pipe1),.Mem_Write_in(Mem_Write_pipe1),.rt_in(rt_pipe1),.alu_output_in(alu_out_final),.RD2_in(RD2_fwd),
    .Reg_Write_out(Reg_Write_pipe2),.Mem_to_Reg_out(Mem_to_Reg_pipe2),.Mem_Write_out(Mem_Write_pipe2),.rt_out(rt_pipe2),.alu_output_out(alu_output_pipe1),.RD2_out(RD2_pipe2));

    mem_io #(.DATA_MEM_FILE(DATA_MEM_FILE)) mem_system(
        .clk(clk), .rst(rst),
        .write_enable(Mem_Write_pipe2), .A(A_mem), .WD(WD_mem), .RD(RD_mem),
        .buttons_raw(buttons_raw),
        .vga_addr(vga_addr), .vga_rdata(vga_rdata),
        .screen_addr(screen_addr), .screen_rdata(screen_rdata)
    );
    assign A_mem = alu_output_pipe1;
    assign WD_mem = RD2_pipe2;

    MEM_WB_reg mem_wb_reg(.clk(clk),.rst(rst),.Reg_Write_in(Reg_Write_pipe2),.Mem_to_Reg_in(Mem_to_Reg_pipe2),.rt_in(rt_pipe2),.alu_output_in(alu_output_pipe1),.RD_mem_in(RD_mem),
    .Reg_Write_out(Reg_Write_pipe3),.Mem_to_Reg_out(Mem_to_Reg_pipe3),.rt_out(rt_pipe3),.alu_output_out(alu_output_pipe2),.RD_mem_out(RD_mem_pipe));

    assign WD3 = Mem_to_Reg_pipe3 ? RD_mem_pipe : alu_output_pipe2;

    assign pc = JumpReg_taken ? srcA_mux :
                jump ? {pc_pipe1[31:28],RD_pipe[25:0],2'b00} :
                Branch_pc ;

    always@(posedge clk)
    begin
        if(rst)
            A <= 32'b0;
        else if(pc_stall)
            A <= A;
        else
            A <= pc;
    end
endmodule
