`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// forwarding_unit
//
// Handles the two "regular" RAW hazard cases for the EX-stage ALU operands:
//   - producer 1 instruction back  (its result sits in the EX/MEM register)
//   - producer 2 instructions back (its result sits in the MEM/WB register)
//
// Load-use hazard detection is NOT here - it's caught one stage earlier
// (in ID) by hazard_detection_unit.v, since it needs a stall, not a forward.
//////////////////////////////////////////////////////////////////////////////////

module forwarding_unit(
    input [4:0] src_1, src_2,              // rs/rt of the instruction currently in EX
    input [4:0] dest_fwd1,                 // rt of EX/MEM stage instr (1-back producer)
    input [4:0] dest_fwd2,                 // rt of MEM/WB stage instr (2-back producer)
    input reg_write_fwd1,                  // EX/MEM stage instr actually writes a register
    input reg_write_fwd2,                  // MEM/WB stage instr actually writes a register

    output reg forward_A_fwd1, forward_B_fwd1,   // forward from EX/MEM (1-back)
    output reg forward_A_fwd2, forward_B_fwd2    // forward from MEM/WB (2-back)
    );

    always @(*) begin
        // Assign every output on every pass through this block - prevents
        // latch inference. No path is allowed to leave an output unassigned.
        forward_A_fwd1 = 1'b0;
        forward_B_fwd1 = 1'b0;
        forward_A_fwd2 = 1'b0;
        forward_B_fwd2 = 1'b0;

        // SrcA: EX/MEM (closer, more recent) takes priority over MEM/WB
        if (reg_write_fwd1 && (dest_fwd1 != 5'd0) && (dest_fwd1 == src_1))
            forward_A_fwd1 = 1'b1;
        else if (reg_write_fwd2 && (dest_fwd2 != 5'd0) && (dest_fwd2 == src_1))
            forward_A_fwd2 = 1'b1;

        // SrcB: same priority rule, independent of SrcA
        if (reg_write_fwd1 && (dest_fwd1 != 5'd0) && (dest_fwd1 == src_2))
            forward_B_fwd1 = 1'b1;
        else if (reg_write_fwd2 && (dest_fwd2 != 5'd0) && (dest_fwd2 == src_2))
            forward_B_fwd2 = 1'b1;
    end
endmodule