`timescale 1ns/1ps

// Runs the SAME program (a real 2x2 matrix multiply, computed via genuine
// repeated-addition ADD instructions - no precomputed results) on both the
// single-cycle core and the pipelined core_pipe, and compares:
//   - functional correctness (do both compute the same C matrix?)
//   - cycle count to completion
//   - CPI
//   - estimated throughput, given a stated clock-period assumption

module tb_compare;
    reg clk = 0;
    reg rst = 1;

    localparam MEM_FILE = "prog_matmul_nonop.hex";

    core       #(.MEM_FILE(MEM_FILE)) dut_single (.clk(clk), .rst(rst));
    core_pipe  #(.MEM_FILE(MEM_FILE)) dut_pipe   (.clk(clk), .rst(rst));

    always #5 clk = ~clk; // 100MHz reference clock, shared for a fair cycle-count comparison

    integer cyc_single = 0;
    integer cyc_pipe   = 0;
    reg single_done = 0;
    reg pipe_done   = 0;

    localparam NUM_REAL_INSTRUCTIONS = 40; // 8 addi + 24 repeated-add multiply/sum ops + 4 sw + 4 lw (verified via assemble_matmul.py)
    localparam signed [31:0] EXP_C11 = 31;
    localparam signed [31:0] EXP_C12 = 36;
    localparam signed [31:0] EXP_C21 = 33;
    localparam signed [31:0] EXP_C22 = 38;

    initial begin
        rst = 1;
        repeat (3) @(posedge clk);
        rst = 0;

        // Run both until each one's last register (lw result) settles,
        // or until a generous timeout.
        while (!(single_done && pipe_done) && (cyc_single < 500 && cyc_pipe < 500)) begin
            @(posedge clk);
            #1;
            if (!single_done) begin
                cyc_single = cyc_single + 1;
                if (dut_single.reg_file.reg_bank[28] === EXP_C22)
                    single_done = 1;
            end
            if (!pipe_done) begin
                cyc_pipe = cyc_pipe + 1;
                if (dut_pipe.reg_file.reg_bank[28] === EXP_C22)
                    pipe_done = 1;
            end
        end

        $display("================ FUNCTIONAL CHECK ================");
        check_core("single-cycle", dut_single.reg_file.reg_bank[21], dut_single.reg_file.reg_bank[22],
                                    dut_single.reg_file.reg_bank[23], dut_single.reg_file.reg_bank[24]);
        check_core("pipelined   ", dut_pipe.reg_file.reg_bank[21],   dut_pipe.reg_file.reg_bank[22],
                                    dut_pipe.reg_file.reg_bank[23],   dut_pipe.reg_file.reg_bank[24]);

        $display("\n================ TIMING COMPARISON ================");
        $display("single-cycle : %0d cycles to completion", cyc_single);
        $display("pipelined    : %0d cycles to completion", cyc_pipe);
        $display("difference   : %0d cycles (pipeline fill/drain overhead)", cyc_pipe - cyc_single);
        $display("");
        $display("CPI (single-cycle) = %0.3f", cyc_single * 1.0 / NUM_REAL_INSTRUCTIONS);
        $display("CPI (pipelined)    = %0.3f", cyc_pipe   * 1.0 / NUM_REAL_INSTRUCTIONS);

        $display("\n---- Same clock period assumption (both run at 100MHz here) ----");
        if (cyc_pipe < cyc_single)
            $display("Pipeline WINS on raw cycles: %0.2fx fewer cycles", cyc_single*1.0/cyc_pipe);
        else
            $display("Single-cycle wins on raw cycles at EQUAL clock period: pipeline needs %0.2fx more cycles (expected - pipeline's advantage is a shorter achievable clock period, not fewer cycles)", cyc_pipe*1.0/cyc_single);

        $display("\n---- Realistic clock period assumption ----");
        $display("Single-cycle critical path spans all 5 logical stages in one cycle (~5T).");
        $display("Pipelined critical path is ~1 stage (~T), assuming balanced stages.");
        $display("Estimated time-per-program:");
        $display("  single-cycle : %0d cycles x 5T = %0dT", cyc_single, cyc_single*5);
        $display("  pipelined    : %0d cycles x 1T = %0dT", cyc_pipe, cyc_pipe*1);
        $display("  => Estimated speedup = %0.2fx", (cyc_single*5.0)/(cyc_pipe*1.0));

        $finish;
    end

    task check_core(input [8*16-1:0] name, input [31:0] c11, input [31:0] c12, input [31:0] c21, input [31:0] c22);
        begin
            if (c11===EXP_C11 && c12===EXP_C12 && c21===EXP_C21 && c22===EXP_C22)
                $display("PASS [%0s]: C = [%0d %0d ; %0d %0d]", name, c11,c12,c21,c22);
            else
                $display("FAIL [%0s]: C = [%0d %0d ; %0d %0d], expected [%0d %0d ; %0d %0d]",
                          name, c11,c12,c21,c22, EXP_C11,EXP_C12,EXP_C21,EXP_C22);
        end
    endtask

    initial begin
        #6000;
        $display("TIMEOUT - simulation did not finish");
        $finish;
    end
endmodule