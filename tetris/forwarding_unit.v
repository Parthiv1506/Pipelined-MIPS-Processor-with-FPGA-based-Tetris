`timescale 1ns / 1ps
module forwarding_unit(
    input [4:0] src_1, src_2,
    input [4:0] dest_fwd1,
    input [4:0] dest_fwd2,
    input reg_write_fwd1,
    input reg_write_fwd2,

    output reg forward_A_fwd1, forward_B_fwd1,
    output reg forward_A_fwd2, forward_B_fwd2
    );

    always @(*) begin
        forward_A_fwd1 = 1'b0;
        forward_B_fwd1 = 1'b0;
        forward_A_fwd2 = 1'b0;
        forward_B_fwd2 = 1'b0;

        if (reg_write_fwd1 && (dest_fwd1 != 5'd0) && (dest_fwd1 == src_1))
            forward_A_fwd1 = 1'b1;
        else if (reg_write_fwd2 && (dest_fwd2 != 5'd0) && (dest_fwd2 == src_1))
            forward_A_fwd2 = 1'b1;

        if (reg_write_fwd1 && (dest_fwd1 != 5'd0) && (dest_fwd1 == src_2))
            forward_B_fwd1 = 1'b1;
        else if (reg_write_fwd2 && (dest_fwd2 != 5'd0) && (dest_fwd2 == src_2))
            forward_B_fwd2 = 1'b1;
    end
endmodule
