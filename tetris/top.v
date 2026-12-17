`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////
// top: Basys3-level wrapper. Runs core_pipe directly off the board's native
// 100MHz clock (CLK_FREQ_HZ below MUST match whatever clock actually reaches
// this module - if a PLL/Clocking Wizard is inserted later to derive a
// different frequency, update CLK_FREQ_HZ so lcd_controller's ~1us tick
// generator stays correct).
//
// Button mapping (firmware side, see tetris_baremetal.c INPUT_REG):
//   buttons_raw[0] = BTN_LEFT, [1] = BTN_RIGHT, [2] = BTN_ROTATE, [3] = BTN_DROP
// Mapped here to Basys3's four directional push buttons. btnC is NOT used
// for game input - reserved for board reset (see rst below).
//
// NOTE: btnC (reset) is NOT debounced or synchronized here - it's assumed
// to be held/released deliberately by a human, and core_pipe/lcd_controller
// both treat rst as a level, not an edge, so a bouncy reset just re-enters
// reset a few extra times harmlessly. Only the four game-control buttons go
// through button_debounce below.
//////////////////////////////////////////////////////////////////////////////

module top #(
    parameter CLK_FREQ_HZ = 100_000_000
)(
    input        clk,        // Basys3 W5, onboard 100MHz oscillator
    input        btnC,       // center button -> reset (board is active-high
                              // on Basys3's XDC-mapped push buttons)
    input        btnL, btnR, btnU, btnD,   // game controls

    output       lcd_rs,
    output       lcd_e,
    output [3:0] lcd_db,     // DB7:DB4 - wire to JHD204A DB7-DB4;
                              // tie JHD204A RW to GND (write-only, unused here)

    output       vga_hsync,
    output       vga_vsync,
    output [3:0] vga_red,
    output [3:0] vga_green,
    output [3:0] vga_blue
    );

    wire rst = btnC;

    wire [7:0] buttons_raw_direct;
    assign buttons_raw_direct[0] = btnL;   // BTN_LEFT
    assign buttons_raw_direct[1] = btnR;   // BTN_RIGHT
    assign buttons_raw_direct[2] = btnU;   // BTN_ROTATE
    assign buttons_raw_direct[3] = btnD;   // BTN_DROP
    assign buttons_raw_direct[7:4] = 4'b0;

    wire [7:0] buttons_raw;
    button_debounce #(
        .WIDTH(8), .CLK_FREQ_HZ(CLK_FREQ_HZ)
    ) debounce (
        .clk(clk), .rst(rst),
        .raw(buttons_raw_direct),
        .debounced(buttons_raw)
    );

    wire [7:0] fb_addr;
    wire [31:0] fb_rdata;

    wire [7:0] screen_addr;
    wire [31:0] screen_rdata;

    core_pipe #(
        .MEM_FILE("instruction_memory_words.hex"),
        .DATA_MEM_FILE("data_memory_words.hex")
    ) cpu (
        .clk(clk), .rst(rst),
        .buttons_raw(buttons_raw),
        .vga_addr(fb_addr),
        .vga_rdata(fb_rdata),
        .screen_addr(screen_addr),
        .screen_rdata(screen_rdata)
    );

    lcd_controller #(
        .CLK_FREQ_HZ(CLK_FREQ_HZ)
    ) lcd (
        .clk(clk), .rst(rst),
        .fb_addr(fb_addr),
        .fb_rdata(fb_rdata),
        .RS(lcd_rs),
        .E(lcd_e),
        .DB(lcd_db)
    );

    vga_controller vga (
        .clk(clk), .rst(rst),
        .hsync(vga_hsync), .vsync(vga_vsync),
        .red(vga_red), .green(vga_green), .blue(vga_blue),
        .video_active(),
        .screen_addr(screen_addr),
        .screen_rdata(screen_rdata)
    );

endmodule
