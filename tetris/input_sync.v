`timescale 1ns / 1ps
module input_sync #(
    parameter WIDTH = 8
)(
    input clk, rst,
    input  [WIDTH-1:0] raw,
    output reg [WIDTH-1:0] synced
    );
    reg [WIDTH-1:0] stage1;
    always @(posedge clk) begin
        if (rst) begin
            stage1 <= {WIDTH{1'b0}};
            synced <= {WIDTH{1'b0}};
        end else begin
            stage1 <= raw;
            synced <= stage1;
        end
    end
endmodule
