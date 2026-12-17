`timescale 1ns / 1ps
module ALU_Control_Unit(
    input [1:0] ALUOp,
    input [5:0] funct,
    output reg [2:0] ALU_Control
    );

always @(*) begin
    case (ALUOp)
        2'b00: ALU_Control = 3'b010; // ADD (addi/addiu/lw/sw)
        2'b01: ALU_Control = 3'b110; // SUB (beq/bne comparator path)
        2'b10: begin
            case (funct)
                6'b100000: ALU_Control = 3'b010;   // ADD
                6'b100001: ALU_Control = 3'b010;   // ADDU
                6'b100010: ALU_Control = 3'b110;   // SUB
                6'b100011: ALU_Control = 3'b110;   // SUBU
                6'b100100: ALU_Control = 3'b000;   // AND
                6'b100101: ALU_Control = 3'b001;   // OR
                6'b101010: ALU_Control = 3'b111;   // SLT
                6'b000000: ALU_Control = 3'b011;   // SLL
                6'b000010: ALU_Control = 3'b100;   // SRL
                6'b000011: ALU_Control = 3'b101;   // SRA
                default:   ALU_Control = 3'b010;
            endcase
        end
        2'b11: ALU_Control = 3'b111; // SLT (slti)
        default: ALU_Control = 3'b010;
    endcase
end
endmodule
