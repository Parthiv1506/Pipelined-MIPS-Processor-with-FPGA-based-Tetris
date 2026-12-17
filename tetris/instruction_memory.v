`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////
// instruction_memory: word-addressed (32-bit) ROM, single read address.
//
// MEM_FILE must be a WORD-format hex file (one 8-hex-digit 32-bit value per
// line, WORDS=MEM_SIZE/4 lines total) - NOT the old byte-per-line format.
// An earlier version tried to $readmemh a byte-per-line file into a temp
// array and pack it into this word array via a for-loop. That worked fine
// in simulation but Vivado's synthesizer refused it ("ignoring non-constant
// assignment in initial block") and left the whole memory UNDRIVEN - the
// design would have booted to nothing on real hardware despite passing
// every simulation check. Loading a word-format file directly with
// $readmemh is the standard, synthesis-safe idiom - no packing logic needed.
//////////////////////////////////////////////////////////////////////////////
module instruction_memory#(
    parameter MEM_SIZE = 4096,
    parameter MEM_FILE = ""
    )(
    input clk,rst,
    input [31:0] A,
    output [31:0] RD
    );
    localparam WORDS = MEM_SIZE/4;
    reg [31:0] mem [0:WORDS-1];
    wire [$clog2(WORDS)-1:0] word_addr = A[$clog2(WORDS)+1:2];

    integer i;
    initial begin
        if (MEM_FILE != "")
            $readmemh(MEM_FILE, mem);
        else
            for (i=0;i<WORDS;i=i+1)
                mem[i] = 32'b0;
    end

    assign RD = mem[word_addr];
endmodule