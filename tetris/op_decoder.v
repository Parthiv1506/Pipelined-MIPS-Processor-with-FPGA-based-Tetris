`timescale 1ns / 1ps
module op_decoder(
    input [31:0] RF_instruction,
    output reg jump,
    output reg Link,
    output reg JumpReg,
    output reg ShiftOp,
    output reg Lui,
    output reg Ori,
    output reg Andi,
    output reg Mem_to_Reg,
    output reg Mem_Write,
    output reg Branch,
    output reg [2:0] BranchType,
    output reg ALU_Src,
    output reg Reg_Dst,
    output reg Reg_Write,
    output reg [1:0] ALUOp
);

always @(*) begin
    jump       = 1'b0;
    Link       = 1'b0;
    JumpReg    = 1'b0;
    ShiftOp    = 1'b0;
    Lui        = 1'b0;
    Ori        = 1'b0;
    Andi       = 1'b0;
    Mem_to_Reg = 1'b0;
    Mem_Write  = 1'b0;
    Branch     = 1'b0;
    BranchType = 3'b000;
    ALU_Src    = 1'b0;
    Reg_Dst    = 1'b0;
    Reg_Write  = 1'b0;
    ALUOp      = 2'b00;

    case (RF_instruction[31:26])

        6'b000000: begin // R-type
            if (RF_instruction[5:0] == 6'b001000) begin
                JumpReg   = 1'b1;
                Reg_Write = 1'b0;
            end else if (RF_instruction[5:0] == 6'b000000 || RF_instruction[5:0] == 6'b000010
                         || RF_instruction[5:0] == 6'b000011) begin
                ShiftOp   = 1'b1;
                Reg_Write = 1'b1;
                Reg_Dst   = 1'b1;
                ALUOp      = 2'b10;
            end else begin
                Reg_Write = 1'b1;
                Reg_Dst   = 1'b1;
                ALUOp      = 2'b10;
            end
        end

        6'b001000: begin // addi
            Reg_Write = 1'b1;
            ALU_Src   = 1'b1;
            ALUOp      = 2'b00;
        end

        6'b001001: begin // addiu
            Reg_Write = 1'b1;
            ALU_Src   = 1'b1;
            ALUOp      = 2'b00;
        end

        6'b100011: begin // lw
            Reg_Write  = 1'b1;
            ALU_Src    = 1'b1;
            Mem_to_Reg = 1'b1;
            ALUOp       = 2'b00;
        end

        6'b101011: begin // sw
            Mem_Write = 1'b1;
            ALU_Src   = 1'b1;
            ALUOp      = 2'b00;
        end

        6'b000100: begin // beq
            Branch = 1'b1;
            BranchType = 3'b000;
            ALUOp   = 2'b01;
        end

        6'b000101: begin // bne
            Branch = 1'b1;
            BranchType = 3'b001;
            ALUOp   = 2'b01;
        end

        6'b000111: begin // bgtz
            Branch = 1'b1;
            BranchType = 3'b100;
        end

        6'b000001: begin // REGIMM: bltz/bgez
            Branch = 1'b1;
            if (RF_instruction[20:16] == 5'b00000)
                BranchType = 3'b010;
            else if (RF_instruction[20:16] == 5'b00001)
                BranchType = 3'b011;
            else
                Branch = 1'b0;
        end

        6'b000010: begin // j
            jump = 1'b1;
        end

        6'b000011: begin // jal
            jump      = 1'b1;
            Link      = 1'b1;
            Reg_Write = 1'b1;
        end

        6'b001111: begin // lui
            Lui       = 1'b1;
            Reg_Write = 1'b1;
        end

        6'b001101: begin // ori
            Ori       = 1'b1;
            Reg_Write = 1'b1;
        end

        6'b001100: begin // andi
            Andi      = 1'b1;
            Reg_Write = 1'b1;
        end

        6'b001010: begin // slti
            ALU_Src   = 1'b1;
            Reg_Write = 1'b1;
            ALUOp      = 2'b11;
        end

        default: ;
    endcase
end
endmodule
