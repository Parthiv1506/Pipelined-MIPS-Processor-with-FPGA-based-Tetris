`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 19.07.2026 19:28:15
// Design Name: 
// Module Name: instruction_memory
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


module instruction_memory#(
    parameter MEM_SIZE=1024,
    parameter MEM_FILE=""
    )(
    input clk,rst,
    input [31:0] A,//address
    output [31:0] RD
    );
    reg [7:0] instruction_memory [0:MEM_SIZE-1];
    
    assign RD = {instruction_memory[A+3],instruction_memory[A+2],instruction_memory[A+1],instruction_memory[A]};

    // Instruction memory is a ROM loaded once at time 0. It must NOT be
    // cleared on rst (that was a bug in the original: rst wiped the whole
    // program every time the core reset).
    initial begin
        if (MEM_FILE != "")
            $readmemh(MEM_FILE, instruction_memory);
    end
endmodule