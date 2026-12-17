`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// core_pipe : 5-stage pipelined MIPS core with:
//   - RAW forwarding (1-back and 2-back, including store data)
//   - load-use hazard detection with 1-cycle stall
//   - branch/jump flush (squashes wrong-path fetches, no more manual NOPs needed)
//////////////////////////////////////////////////////////////////////////////////

module core_pipe#(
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

    wire [31:0] srcA_mux,srcB_mux,alu_out;
    wire [2:0] alu_control;
    wire branch_out,ALUSrc,RegWrite ;

    wire [31:0] A_mem,WD_mem,RD_mem;
    wire MemWrite, MemToReg ;
    wire jump;
    wire [31:0] Branch_pc;
    wire Branch ;

    wire[1:0] ALUOp;
    //if id
    wire [31:0] pc_pipe1,RD_pipe;
    //id ex
    wire Reg_Write_pipe1, Mem_to_Reg_pipe1, Mem_Write_pipe1, Branch_pipe, ALU_Src_pipe;
    wire [1:0] ALUOp_pipe;
    wire [4:0] rt_pipe1,src_1_pipe1,src_2_pipe1;
    wire [31:0] pc_pipe2,RD1_pipe,RD2_pipe1,sign_extend_pipe;
    wire [5:0] funct_pipe;

    //ex mem
    wire Reg_Write_pipe2, Mem_to_Reg_pipe2, Mem_Write_pipe2;
    wire [4:0] rt_pipe2;
    wire [31:0] alu_output_pipe1,RD2_pipe2;

    //mem wb
    wire Reg_Write_pipe3,Mem_to_Reg_pipe3;
    wire [4:0] rt_pipe3;
    wire [31:0] alu_output_pipe2,RD_mem_pipe;

    // ---- hazard control signals ----
    wire load_use_stall;
    wire branch_taken;
    wire if_id_stall, if_id_flush, id_ex_flush, pc_stall;

    instruction_memory #(.MEM_FILE(MEM_FILE)) inst_mem(.clk(clk),.rst(rst),.A(A),.RD(RD));

    IF_ID_reg if_id_reg(.clk(clk),.rst(rst),.stall(if_id_stall),.flush(if_id_flush),.pc_in(A+32'd4),.RD_in(RD),.pc_out(pc_pipe1),.RD_out(RD_pipe));

    op_decoder control_unit(.RF_instruction(RD_pipe),.jump(jump),.Mem_to_Reg(MemToReg),.Mem_Write(MemWrite),.Branch(Branch),.ALU_Src(ALUSrc),.Reg_Dst(RegDst),.Reg_Write(RegWrite),.ALUOp(ALUOp));

    register_file reg_file(.clk(clk),.rst(rst),.write_enable(Reg_Write_pipe3),.A1(A1),.A2(A2),.A3(rt_pipe3),.WD(WD3),.RD1(RD1),.RD2(RD2));
    assign A1 = RD_pipe[25:21];
    assign A2 = RD_pipe[20:16];
    assign A3 = RegDst ? RD_pipe[15:11] : RD_pipe[20:16] ;

    // ---- load-use hazard detection (ID stage vs ID/EX stage) ----
    hazard_detection_unit hazard_unit(.Mem_to_Reg_pipe1(Mem_to_Reg_pipe1),.rt_pipe1(rt_pipe1),.A1(A1),.A2(A2),.load_use_stall(load_use_stall));

    // branch resolves in EX; jump resolves in ID (combinational, from RD_pipe/jump above)
    assign branch_taken = Branch_pipe & branch_out;

    // PC and IF/ID freeze only for load-use (waiting for the load to clear EX)
    assign pc_stall    = load_use_stall;
    assign if_id_stall = load_use_stall;

    // IF/ID must be squashed on a taken branch OR jump (wrong-path fetch in flight)
    assign if_id_flush = branch_taken | jump;
    // ID/EX must be squashed on a taken branch (wrong-path instr already in ID)
    // OR to insert the load-use bubble
    assign id_ex_flush = branch_taken | load_use_stall;

    ID_EX_reg id_ex_reg (.clk(clk),.rst(rst),.flush(id_ex_flush),.Reg_Write_in(RegWrite),.Mem_to_Reg_in(MemToReg),.Mem_Write_in(MemWrite),.Branch_in(Branch),.ALU_Src_in(ALUSrc),.ALUOp_in(ALUOp),.rt_in(A3),.funct_in(RD_pipe[5:0]),.pc_in(pc_pipe1),.RD1_in(RD1),.RD2_in(RD2),.sign_extend_in({{16{RD_pipe[15]}}, RD_pipe[15:0]}),.src_1(A1),.src_2(A2),
    .Reg_Write_out(Reg_Write_pipe1),.Mem_to_Reg_out(Mem_to_Reg_pipe1),.Mem_Write_out(Mem_Write_pipe1),.Branch_out(Branch_pipe),.ALU_Src_out(ALU_Src_pipe),.ALUOp_out(ALUOp_pipe),.rt_out(rt_pipe1),.funct_out(funct_pipe),.pc_out(pc_pipe2),.RD1_out(RD1_pipe),.RD2_out(RD2_pipe1),.sign_extend_out(sign_extend_pipe),.src_1_out(src_1_pipe1),.src_2_out(src_2_pipe1));


    wire forward_A_fwd1,forward_B_fwd1,forward_A_fwd2,forward_B_fwd2;
    forwarding_unit fwd(.src_1(src_1_pipe1),.src_2(src_2_pipe1),.dest_fwd1(rt_pipe2),.dest_fwd2(rt_pipe3),.reg_write_fwd1(Reg_Write_pipe2),.reg_write_fwd2(Reg_Write_pipe3),.forward_A_fwd1(forward_A_fwd1),.forward_B_fwd1(forward_B_fwd1),.forward_A_fwd2(forward_A_fwd2),.forward_B_fwd2(forward_B_fwd2));

    ALU alu(.SrcA(srcA_mux),.SrcB(srcB_mux),.ALU_Control(alu_control),.OUT(alu_out),.branch_out(branch_out));

    // Forward BEFORE selecting immediate-vs-register - forwarding must never
    // apply when this instruction actually uses an immediate operand.
    assign srcA_mux = forward_A_fwd1 ? alu_output_pipe1 : (forward_A_fwd2 ? WD3 : RD1_pipe);

    wire [31:0] RD2_fwd = forward_B_fwd1 ? alu_output_pipe1 : (forward_B_fwd2 ? WD3 : RD2_pipe1);
    assign srcB_mux = ALU_Src_pipe ? sign_extend_pipe : RD2_fwd;

    ALU_Control_Unit alu_ctrl(.ALUOp(ALUOp_pipe),.funct(funct_pipe),.ALU_Control(alu_control));

    assign Branch_pc = branch_taken ? ((sign_extend_pipe << 2) + pc_pipe2): (A + 32'd4);


    // Store data forwarded (RD2_fwd) THEN captured into EX_MEM_reg - the actual
    // memory write happens one stage later (MEM), so this value must be
    // pipelined, not left as a live combinational signal.
    EX_MEM_reg ex_mem_reg(.clk(clk),.rst(rst),.Reg_Write_in(Reg_Write_pipe1),.Mem_to_Reg_in(Mem_to_Reg_pipe1),.Mem_Write_in(Mem_Write_pipe1),.rt_in(rt_pipe1),.alu_output_in(alu_out),.RD2_in(RD2_fwd),
    .Reg_Write_out(Reg_Write_pipe2),.Mem_to_Reg_out(Mem_to_Reg_pipe2),.Mem_Write_out(Mem_Write_pipe2),.rt_out(rt_pipe2),.alu_output_out(alu_output_pipe1),.RD2_out(RD2_pipe2));

    data_memory data_mem(.clk(clk),.rst(rst),.write_enable(Mem_Write_pipe2),.A(A_mem),.WD(WD_mem),.RD(RD_mem));
    assign A_mem = alu_output_pipe1;
    assign WD_mem = RD2_pipe2;

    MEM_WB_reg mem_wb_reg(.clk(clk),.rst(rst),.Reg_Write_in(Reg_Write_pipe2),.Mem_to_Reg_in(Mem_to_Reg_pipe2),.rt_in(rt_pipe2),.alu_output_in(alu_output_pipe1),.RD_mem_in(RD_mem),
    .Reg_Write_out(Reg_Write_pipe3),.Mem_to_Reg_out(Mem_to_Reg_pipe3),.rt_out(rt_pipe3),.alu_output_out(alu_output_pipe2),.RD_mem_out(RD_mem_pipe));

    assign WD3 = Mem_to_Reg_pipe3 ? RD_mem_pipe : alu_output_pipe2;

    // jump/branch targets computed from pc_pipe1/pc_pipe2 (the pipelined,
    // stage-correct PC values), not the raw "pc" wire (which would be a
    // combinational feedback loop).
    // Branch (resolved in EX) takes priority over jump (resolved in ID).
    // Without this, a taken branch coinciding with a DIFFERENT, wrong-path
    // jump instruction that happens to be sitting in ID at that exact
    // moment (about to be flushed by id_ex_flush anyway) would let that
    // stale jump's target win the mux - silently redirecting PC to the
    // wrong place even though the branch correctly resolved. Caught via a
    // loop program (lw+use stall, backward jump, exit branch) that the
    // original straight-line test program never exercised.
    assign pc = branch_taken ? Branch_pc
              : jump         ? {pc_pipe1[31:28],RD_pipe[25:0],2'b00}
              : Branch_pc ;

    always@(posedge clk)
    begin
        if(rst)
            A <= 32'b0;
        else if(pc_stall)
            A <= A;          // hold - waiting out the load-use bubble
        else
            A <= pc;
    end
endmodule
