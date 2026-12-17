`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 19.07.2026 13:54:27
// Design Name: 
// Module Name: ALU_Control_Unit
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



module ALU_Control_Unit(

    input  [1:0] ALUOp,
    input  [5:0] funct,

    output reg [2:0] ALU_Control

);

always @(*) begin

    case (ALUOp)

        // lw, sw, addi
        // ALU performs ADD
        2'b00:
            ALU_Control = 3'b010;

        // beq
        // ALU performs SUB
        2'b01:
            ALU_Control = 3'b110;

        // R-type instructions
        2'b10:
        begin
            case (funct)

                6'b100000: ALU_Control = 3'b010;   // ADD
                6'b100010: ALU_Control = 3'b110;   // SUB
                6'b100100: ALU_Control = 3'b000;   // AND
                6'b100101: ALU_Control = 3'b001;   // OR
                6'b101010: ALU_Control = 3'b111;   // SLT

                default:  ALU_Control = 3'b010;    // Safe default

            endcase
        end

        default:
            ALU_Control = 3'b010;

    endcase

end

endmodule
