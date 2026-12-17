module op_decoder(

    input [31:0] RF_instruction,

    output reg jump,
    output reg Mem_to_Reg,
    output reg Mem_Write,
    output reg Branch,
    output reg ALU_Src,
    output reg Reg_Dst,
    output reg Reg_Write,
    output reg [1:0] ALUOp

);

always @(*) begin

    // Default values
    jump       = 1'b0;
    Mem_to_Reg = 1'b0;
    Mem_Write  = 1'b0;
    Branch     = 1'b0;
    ALU_Src    = 1'b0;
    Reg_Dst    = 1'b0;
    Reg_Write  = 1'b0;
    ALUOp      = 2'b00;

    case (RF_instruction[31:26])

        // R-type
        6'b000000: begin
            Reg_Write = 1'b1;
            Reg_Dst   = 1'b1;
            ALUOp      = 2'b10;
        end

        // lw
        6'b100011: begin
            Reg_Write  = 1'b1;
            ALU_Src    = 1'b1;
            Mem_to_Reg = 1'b1;
            ALUOp       = 2'b00;
        end

        // sw
        6'b101011: begin
            Mem_Write = 1'b1;
            ALU_Src   = 1'b1;
            ALUOp      = 2'b00;
        end

        // beq
        6'b000100: begin
            Branch = 1'b1;
            ALUOp   = 2'b01;
        end

        // addi
        6'b001000: begin
            Reg_Write = 1'b1;
            ALU_Src   = 1'b1;
            ALUOp      = 2'b00;
        end

        // j
        6'b000010: begin
            jump = 1'b1;
        end

        default: begin
            // Keep default values
        end

    endcase

end

endmodule
