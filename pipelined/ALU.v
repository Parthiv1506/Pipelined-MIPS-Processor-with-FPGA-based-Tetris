module ALU(
    input  [31:0] SrcA,
    input  [31:0] SrcB,
    input  [2:0]  ALU_Control,
    output reg [31:0] OUT,
    output branch_out
    );

// Branch comparator (combinational)
assign branch_out = (SrcA == SrcB);

// ALU (combinational)
always @(*) begin
    case (ALU_Control)

        3'b000: OUT = SrcA & SrcB;                                   // AND

        3'b001: OUT = SrcA | SrcB;                                   // OR

        3'b010: OUT = SrcA + SrcB;                                   // ADD

        3'b110: OUT = SrcA - SrcB;                                   // SUB

        3'b111: OUT = ($signed(SrcA) < $signed(SrcB))
                        ? 32'd1 : 32'd0;                             // SLT

        default: OUT = 32'd0;

    endcase
end

endmodule