`timescale 1ns / 1ps
module hazard_detection_unit(
    input Mem_to_Reg_pipe1,
    input [4:0] rt_pipe1,
    input [4:0] A1, A2,
    output load_use_stall
    );
    assign load_use_stall = Mem_to_Reg_pipe1 &&
                             (rt_pipe1 != 5'd0) &&
                             ((rt_pipe1 == A1) || (rt_pipe1 == A2));
endmodule
