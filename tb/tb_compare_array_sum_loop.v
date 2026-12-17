`timescale 1ns/1ps

// Runs TWO different programs on both the single-cycle core and the
// pipelined core_pipe:
//   1. A straight-line 2x2 matrix multiply (no branches, no load-use
//      hazards) - the "best case" for the pipeline, since forwarding
//      resolves every RAW hazard with zero stalls.
//   2. A 4-element array-sum loop with a genuine load-use hazard on every
//      iteration (lw immediately followed by an instruction that needs the
//      loaded value) and a taken backward jump/branch every iteration -
//      the "realistic case" that actually exercises the hazard detection,
//      stall, and flush logic the first program never touches.
//
// For each program, reports: functional correctness, cycle count, CPI,
// IPC, stall cycles, control-hazard flush cycles, and forwarding-event
// cycles - then a combined summary comparing both programs side by side.

module tb_compare;
    reg clk = 0;
    reg rst = 1;
    always #5 clk = ~clk; // 100MHz reference clock, shared for a fair comparison

    // ---------------- Program 1: matmul (straight-line, no hazards) ----------------
    localparam MATMUL_FILE = "prog_matmul_nonop.hex";
    core       #(.MEM_FILE(MATMUL_FILE)) mm_single (.clk(clk), .rst(rst));
    core_pipe  #(.MEM_FILE(MATMUL_FILE)) mm_pipe   (.clk(clk), .rst(rst));

    // ---------------- Program 2: array-sum loop (load-use stall + branch/jump flush) ----------------
    localparam LOOP_FILE = "prog_arraysum_loop.hex";
    core       #(.MEM_FILE(LOOP_FILE)) lp_single (.clk(clk), .rst(rst));
    core_pipe  #(.MEM_FILE(LOOP_FILE)) lp_pipe   (.clk(clk), .rst(rst));

    // ---------------- completion tracking ----------------
    integer cyc_mm_single = 0, cyc_mm_pipe = 0;
    integer cyc_lp_single = 0, cyc_lp_pipe = 0;
    reg mm_single_done = 0, mm_pipe_done = 0;
    reg lp_single_done = 0, lp_pipe_done = 0;

    localparam MATMUL_INSTRUCTIONS = 40; // 8 addi + 24 add + 4 sw + 4 lw
    localparam LOOP_INSTRUCTIONS_DYNAMIC = 8 + 3 + (4*6) - 1;
    // static program is 18 instructions, but 4 loop iterations each execute
    // 6 instructions (lw,add,addi,addi,beq,j) except the last which skips
    // the trailing j (exits via beq instead) - 8 setup + 3 loop-setup +
    // 4*6 - 1 = 34 dynamic instructions actually executed

    localparam signed [31:0] EXP_C11 = 31, EXP_C12 = 36, EXP_C21 = 33, EXP_C22 = 38;
    localparam signed [31:0] EXP_SUM = 100;

    // ---------------- hazard/KPI counters (pipelined cores only - the
    // single-cycle core has no concept of stalls/flushes/forwarding) ----------------
    integer mm_stall_cycles = 0, mm_flush_cycles = 0, mm_fwd_cycles = 0;
    integer lp_stall_cycles = 0, lp_flush_cycles = 0, lp_fwd_cycles = 0;

    always @(posedge clk) begin
        if (!rst) begin
            if (!mm_pipe_done) begin
                if (mm_pipe.load_use_stall) mm_stall_cycles = mm_stall_cycles + 1;
                if (mm_pipe.if_id_flush)    mm_flush_cycles = mm_flush_cycles + 1;
                if (mm_pipe.forward_A_fwd1 || mm_pipe.forward_B_fwd1 ||
                    mm_pipe.forward_A_fwd2 || mm_pipe.forward_B_fwd2)
                    mm_fwd_cycles = mm_fwd_cycles + 1;
            end
            if (!lp_pipe_done) begin
                if (lp_pipe.load_use_stall) lp_stall_cycles = lp_stall_cycles + 1;
                if (lp_pipe.if_id_flush)    lp_flush_cycles = lp_flush_cycles + 1;
                if (lp_pipe.forward_A_fwd1 || lp_pipe.forward_B_fwd1 ||
                    lp_pipe.forward_A_fwd2 || lp_pipe.forward_B_fwd2)
                    lp_fwd_cycles = lp_fwd_cycles + 1;
            end
        end
    end

    initial begin
        rst = 1;
        repeat (3) @(posedge clk);
        rst = 0;

        while (!(mm_single_done && mm_pipe_done && lp_single_done && lp_pipe_done)
               && (cyc_mm_single < 500 && cyc_mm_pipe < 500 && cyc_lp_single < 500 && cyc_lp_pipe < 500)) begin
            @(posedge clk);
            #1;
            if (!mm_single_done) begin
                cyc_mm_single = cyc_mm_single + 1;
                if (mm_single.reg_file.reg_bank[28] === EXP_C22) mm_single_done = 1;
            end
            if (!mm_pipe_done) begin
                cyc_mm_pipe = cyc_mm_pipe + 1;
                if (mm_pipe.reg_file.reg_bank[28] === EXP_C22) mm_pipe_done = 1;
            end
            if (!lp_single_done) begin
                cyc_lp_single = cyc_lp_single + 1;
                if (lp_single.reg_file.reg_bank[3] === EXP_SUM) lp_single_done = 1;
            end
            if (!lp_pipe_done) begin
                cyc_lp_pipe = cyc_lp_pipe + 1;
                if (lp_pipe.reg_file.reg_bank[3] === EXP_SUM) lp_pipe_done = 1;
            end
        end

        $display("========================================================================");
        $display(" PROGRAM 1: matmul (straight-line, zero data/control hazards)");
        $display("========================================================================");
        check_matmul("single-cycle", mm_single.reg_file.reg_bank[21], mm_single.reg_file.reg_bank[22],
                                       mm_single.reg_file.reg_bank[23], mm_single.reg_file.reg_bank[24]);
        check_matmul("pipelined   ", mm_pipe.reg_file.reg_bank[21],   mm_pipe.reg_file.reg_bank[22],
                                       mm_pipe.reg_file.reg_bank[23],   mm_pipe.reg_file.reg_bank[24]);
        $display("  cycles          : single-cycle=%0d   pipelined=%0d   (fill/drain overhead=%0d)",
                  cyc_mm_single, cyc_mm_pipe, cyc_mm_pipe - cyc_mm_single);
        $display("  CPI             : single-cycle=%0.3f   pipelined=%0.3f",
                  cyc_mm_single*1.0/MATMUL_INSTRUCTIONS, cyc_mm_pipe*1.0/MATMUL_INSTRUCTIONS);
        $display("  IPC             : single-cycle=%0.3f   pipelined=%0.3f",
                  MATMUL_INSTRUCTIONS*1.0/cyc_mm_single, MATMUL_INSTRUCTIONS*1.0/cyc_mm_pipe);
        $display("  stall cycles    : %0d", mm_stall_cycles);
        $display("  flush cycles    : %0d", mm_flush_cycles);
        $display("  forwarding-active cycles : %0d  (%0.1f%% of pipelined cycles - hazards resolved without stalling)",
                  mm_fwd_cycles, mm_fwd_cycles*100.0/cyc_mm_pipe);

        $display("");
        $display("========================================================================");
        $display(" PROGRAM 2: array-sum loop (load-use stall + branch/jump flush every iter)");
        $display("========================================================================");
        check_sum("single-cycle", lp_single.reg_file.reg_bank[3]);
        check_sum("pipelined   ", lp_pipe.reg_file.reg_bank[3]);
        $display("  cycles          : single-cycle=%0d   pipelined=%0d   (overhead=%0d)",
                  cyc_lp_single, cyc_lp_pipe, cyc_lp_pipe - cyc_lp_single);
        $display("  CPI             : single-cycle=%0.3f   pipelined=%0.3f",
                  cyc_lp_single*1.0/LOOP_INSTRUCTIONS_DYNAMIC, cyc_lp_pipe*1.0/LOOP_INSTRUCTIONS_DYNAMIC);
        $display("  IPC             : single-cycle=%0.3f   pipelined=%0.3f",
                  LOOP_INSTRUCTIONS_DYNAMIC*1.0/cyc_lp_single, LOOP_INSTRUCTIONS_DYNAMIC*1.0/cyc_lp_pipe);
        $display("  stall cycles    : %0d  (load-use hazard: lw followed immediately by its use)",
                  lp_stall_cycles);
        $display("  flush cycles    : %0d  (taken backward jump/branch every loop iteration)",
                  lp_flush_cycles);
        $display("  forwarding-active cycles : %0d  (%0.1f%% of pipelined cycles)",
                  lp_fwd_cycles, lp_fwd_cycles*100.0/cyc_lp_pipe);

        $display("");
        $display("========================================================================");
        $display(" SUMMARY: pipeline overhead scales with hazard density, not program size");
        $display("========================================================================");
        $display("  matmul (0 hazards/instr)      : pipeline needs %0.2fx the cycles of single-cycle",
                  cyc_mm_pipe*1.0/cyc_mm_single);
        $display("  array-sum (hazards every iter): pipeline needs %0.2fx the cycles of single-cycle",
                  cyc_lp_pipe*1.0/cyc_lp_single);
        $display("");
        $display("  Even in the hazard-heavy case, single-cycle's ~5x-longer critical path");
        $display("  (all 5 logical stages combinational in one cycle, vs ~1 balanced stage");
        $display("  for the pipeline) still gives the pipeline a net latency win:");
        $display("    single-cycle : %0d cycles x 5T = %0dT", cyc_lp_single, cyc_lp_single*5);
        $display("    pipelined    : %0d cycles x 1T = %0dT", cyc_lp_pipe, cyc_lp_pipe*1);
        $display("    => estimated speedup on the hazard-heavy program = %0.2fx",
                  (cyc_lp_single*5.0)/(cyc_lp_pipe*1.0));

        $finish;
    end

    task check_matmul(input [8*16-1:0] name, input [31:0] c11, input [31:0] c12, input [31:0] c21, input [31:0] c22);
        begin
            if (c11===EXP_C11 && c12===EXP_C12 && c21===EXP_C21 && c22===EXP_C22)
                $display("  PASS [%0s]: C = [%0d %0d ; %0d %0d]", name, c11,c12,c21,c22);
            else
                $display("  FAIL [%0s]: C = [%0d %0d ; %0d %0d], expected [%0d %0d ; %0d %0d]",
                          name, c11,c12,c21,c22, EXP_C11,EXP_C12,EXP_C21,EXP_C22);
        end
    endtask

    task check_sum(input [8*16-1:0] name, input signed [31:0] sum);
        begin
            if (sum === EXP_SUM)
                $display("  PASS [%0s]: sum = %0d", name, sum);
            else
                $display("  FAIL [%0s]: sum = %0d, expected %0d", name, sum, EXP_SUM);
        end
    endtask

    initial begin
        #10000;
        $display("TIMEOUT - simulation did not finish");
        $finish;
    end
endmodule