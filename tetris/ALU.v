`timescale 1ns / 1ps
module ALU(
    input  [31:0] SrcA,
    input  [31:0] SrcB,
    input  [2:0]  ALU_Control,
    output reg [31:0] OUT,
    output branch_out
    );

assign branch_out = (SrcA == SrcB);

always @(*) begin
    case (ALU_Control)
        3'b000: OUT = SrcA & SrcB;
        3'b001: OUT = SrcA | SrcB;
        3'b010: OUT = SrcA + SrcB;
        3'b110: OUT = SrcA - SrcB;
        3'b111: OUT = ($signed(SrcA) < $signed(SrcB)) ? 32'd1 : 32'd0;
        3'b011: OUT = SrcA << SrcB[4:0];
        3'b100: OUT = SrcA >> SrcB[4:0];
        3'b101: OUT = $signed(SrcA) >>> SrcB[4:0];
        default: OUT = 32'd0;
    endcase
end
endmodule
