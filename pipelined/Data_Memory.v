`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 19.07.2026 19:09:01
// Design Name: 
// Module Name: Data_Memory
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


module data_memory#(
    parameter MEM_SIZE = 1024
    )(
    input clk,rst,write_enable,
    input [31:0] A ,//arrd to store (output of ALU)
    input [31:0] WD, //write data
    output [31:0] RD //read data
    );
    reg [7:0] data_memory [0:MEM_SIZE-1];
    
    assign RD = {data_memory[A+3],data_memory[A+2],data_memory[A+1],data_memory[A]};
    integer i;
    always@(posedge clk)
    begin
        if(rst)
        begin
            for(i=0;i<MEM_SIZE;i=i+1)
            data_memory[i] <= 8'b0;
        end
        else if(write_enable)
        begin
            data_memory[A] <= WD[7:0];
            data_memory[A+1] <= WD[15:8];
            data_memory[A+2] <= WD[23:16];
            data_memory[A+3] <= WD[31:24];
        end
    end
endmodule

