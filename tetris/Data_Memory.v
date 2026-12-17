`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////
// data_memory: word-addressed (32-bit), single write address per cycle.
//
// MEM_FILE must be a WORD-format hex file (one 8-hex-digit 32-bit value per
// line, WORDS=MEM_SIZE/4 lines total) - NOT the old byte-per-line format.
// See instruction_memory.v for why: a byte-per-line file loaded via a temp
// array + packing loop worked in simulation but left the memory undriven
// in real synthesis. Loading a word-format file directly with $readmemh is
// the standard, synthesis-safe idiom.
//////////////////////////////////////////////////////////////////////////////
module data_memory#(
    parameter MEM_SIZE = 4096,
    parameter MEM_FILE = ""
    )(
    input clk,rst,write_enable,
    input [31:0] A,
    input [31:0] WD,
    output [31:0] RD
    );
    localparam WORDS = MEM_SIZE/4;
    reg [31:0] data_memory [0:WORDS-1];
    wire [$clog2(WORDS)-1:0] word_addr = A[$clog2(WORDS)+1:2];

    assign RD = data_memory[word_addr];

    integer i;
    initial begin
        if (MEM_FILE != "")
            $readmemh(MEM_FILE, data_memory);
        else
            for (i=0;i<WORDS;i=i+1)
                data_memory[i] = 32'b0;
    end

    always@(posedge clk)
    begin
        if(rst)
        begin
        end
        else if(write_enable)
        begin
            data_memory[word_addr] <= WD;
        end
    end
endmodule