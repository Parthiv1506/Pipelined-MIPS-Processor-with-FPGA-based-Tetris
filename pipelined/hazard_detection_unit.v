`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// hazard_detection_unit
//
// Catches the ONE case forwarding can't fix: a load immediately followed by
// an instruction that needs the loaded value. The loaded data isn't ready
// until the end of the load's MEM stage, so there's nothing to forward at
// the moment the consumer needs it in EX - the pipeline has to stall for
// exactly one cycle instead.
//
// This must be checked ONE STAGE EARLIER than regular forwarding: by the
// time the consumer reaches EX, it already read the (wrong) register value
// back when it was in ID, one cycle prior - too late to stall. So this unit
// compares the instruction currently in ID (the consumer, about to be
// latched into ID_EX_reg) against the instruction currently in ID/EX (the
// producer, one stage ahead - i.e. the load itself).
//////////////////////////////////////////////////////////////////////////////////

module hazard_detection_unit(
    input Mem_to_Reg_pipe1,      // is the ID/EX-stage instruction a load?
    input [4:0] rt_pipe1,        // its destination register
    input [4:0] A1, A2,          // source registers of the instruction currently in ID

    output load_use_stall
    );

    assign load_use_stall = Mem_to_Reg_pipe1 &&
                             (rt_pipe1 != 5'd0) &&
                             ((rt_pipe1 == A1) || (rt_pipe1 == A2));
endmodule