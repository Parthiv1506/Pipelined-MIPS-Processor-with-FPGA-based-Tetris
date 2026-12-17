`timescale 1ns/1ps

module tb_core;
    reg clk = 0;
    reg rst = 1;

    core #(.MEM_FILE("prog.hex")) dut (.clk(clk), .rst(rst));

    always #5 clk = ~clk; // 100MHz

    integer errors = 0;

    task check(input [4:0] regnum, input [31:0] expected, input [8*20-1:0] name);
        reg [31:0] got;
        begin
            got = dut.reg_file.reg_bank[regnum];
            if (got !== expected) begin
                $display("FAIL: %0s ($%0d) = %0d (0x%08h), expected %0d (0x%08h)",
                          name, regnum, got, got, expected, expected);
                errors = errors + 1;
            end else begin
                $display("PASS: %0s ($%0d) = %0d", name, regnum, got);
            end
        end
    endtask

    initial begin
        // hold reset for a few cycles, then release
        rst = 1;
        repeat (3) @(posedge clk);
        rst = 0;

        // run enough cycles for all 12 instructions to retire (single-cycle => ~12 cycles)
        repeat (20) @(posedge clk);

        $display("---- register check ----");
        check(1,  10,  "addi $1,$0,10");
        check(2,  20,  "addi $2,$0,20");
        check(3,  30,  "add  $3,$1,$2");
        check(4,  10,  "sub  $4,$2,$1");
        check(5,  30,  "lw   $5,0($0)");
        check(6,  0,   "and  $6,$1,$2");
        check(7,  30,  "or   $7,$1,$2");
        check(8,  1,   "slt  $8,$1,$2");
        check(9,  0,   "addi $9 (must be SKIPPED by beq)");
        check(10, 111, "addi $10,$0,111 (branch target)");

        if (errors == 0)
            $display("\nALL TESTS PASSED");
        else
            $display("\n%0d TEST(S) FAILED", errors);

        $finish;
    end

    // safety timeout
    initial begin
        #2000;
        $display("TIMEOUT - simulation did not finish");
        $finish;
    end
endmodule