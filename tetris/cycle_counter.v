`timescale 1ns / 1ps
module cycle_counter(
    input clk, rst,
    output [31:0] count
    );
    reg [31:0] cnt;
    always @(posedge clk) begin
        if (rst) cnt <= 32'b0;
        else cnt <= cnt + 32'd1;
    end
    assign count = cnt;
endmodule
