`timescale 1ns / 1ps
module mem_io #(
    parameter DATA_MEM_FILE = "",
    parameter RAM_SIZE      = 4096,
    parameter FB_CELLS      = 240,   // SCREEN_COLS(20) x BOARD_H(12) - grown from the
                                       // original 20x4=80 (sized for the JHD204A LCD) to
                                       // give the game real vertical room to fall on VGA
    parameter FB_BASE       = 32'h0000_2000,
    parameter INPUT_ADDR    = 32'h0000_3000,
    parameter TIMER_ADDR    = 32'h0000_3004
)(
    input clk, rst,
    input        write_enable,
    input [31:0] A,
    input [31:0] WD,
    output [31:0] RD,

    input [7:0] buttons_raw,

    input      [$clog2(FB_CELLS)-1:0] vga_addr,
    output     [31:0]                 vga_rdata,

    // second, independent framebuffer read port for real VGA output -
    // "vga_addr"/"vga_rdata" above are historically named but actually
    // feed the LCD; these new ports feed the actual VGA controller
    input      [$clog2(FB_CELLS)-1:0] screen_addr,
    output     [31:0]                 screen_rdata
    );

    localparam FB_TOP = FB_BASE + (FB_CELLS*4);

    wire is_fb    = (A >= FB_BASE) && (A < FB_TOP);
    wire is_input = (A == INPUT_ADDR);
    wire is_timer = (A == TIMER_ADDR);
    wire is_ram   = !is_fb && !is_input && !is_timer;

    wire [31:0] ram_rdata;
    data_memory #(.MEM_SIZE(RAM_SIZE), .MEM_FILE(DATA_MEM_FILE)) ram (
        .clk(clk), .rst(rst),
        .write_enable(write_enable && is_ram),
        .A(A), .WD(WD), .RD(ram_rdata)
    );

    wire [$clog2(FB_CELLS)-1:0] fb_cell_addr = (A - FB_BASE) >> 2;
    wire [31:0] fb_rdata;
    framebuffer #(.CELLS(FB_CELLS)) fb (
        .clk(clk), .rst(rst),
        .a_write_enable(write_enable && is_fb),
        .a_addr(fb_cell_addr),
        .a_wdata(WD),
        .a_rdata(fb_rdata),
        .b_addr(vga_addr),
        .b_rdata(vga_rdata),
        .c_addr(screen_addr),
        .c_rdata(screen_rdata)
    );

    wire [7:0] buttons_synced;
    input_sync #(.WIDTH(8)) btn_sync (
        .clk(clk), .rst(rst),
        .raw(buttons_raw),
        .synced(buttons_synced)
    );
    wire [31:0] input_rdata = {24'b0, buttons_synced};

    wire [31:0] timer_rdata;
    cycle_counter timer(.clk(clk), .rst(rst), .count(timer_rdata));

    assign RD = is_fb    ? fb_rdata :
                is_input  ? input_rdata :
                is_timer  ? timer_rdata :
                ram_rdata;

endmodule
