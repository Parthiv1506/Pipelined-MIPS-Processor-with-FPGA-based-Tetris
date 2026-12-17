`timescale 1ns / 1ps
module framebuffer #(
    parameter CELLS = 200
)(
    input clk, rst,
    input                          a_write_enable,
    input      [$clog2(CELLS)-1:0] a_addr,
    input      [31:0]              a_wdata,
    output     [31:0]              a_rdata,
    input      [$clog2(CELLS)-1:0] b_addr,
    output     [31:0]              b_rdata,
    // third independent read port - added for VGA output, running
    // alongside the existing LCD-connected b port without disturbing it
    input      [$clog2(CELLS)-1:0] c_addr,
    output     [31:0]              c_rdata
    );

    reg [31:0] cells [0:CELLS-1];
    integer i;

    initial begin
        for (i=0;i<CELLS;i=i+1) cells[i] = 32'b0;
    end

    always @(posedge clk) begin
        if (rst) begin
            for (i=0;i<CELLS;i=i+1) cells[i] <= 32'b0;
        end else if (a_write_enable) begin
            cells[a_addr] <= a_wdata;
        end
    end

    assign a_rdata = cells[a_addr];
    assign b_rdata = cells[b_addr];
    assign c_rdata = cells[c_addr];
endmodule
