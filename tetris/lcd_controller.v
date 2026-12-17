`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// lcd_controller: drives a JHD204A (HD44780-compatible, 20 cols x 4 rows)
// character LCD in 4-bit mode (RS, E, DB[7:4]). RW is tied low externally
// (write-only, never reads back).
//
// KNOWN HD44780 QUIRK handled here: on a 20x4 display, the four rows do NOT
// have contiguous DDRAM addresses:
//   row 0 -> 0x00-0x13   row 2 -> 0x14-0x27
//   row 1 -> 0x40-0x53   row 3 -> 0x54-0x67
//
// Structure: a small ROM drives the fixed power-on init sequence (each
// entry = RS bit, 4-bit nibble, microseconds to wait after sending it).
// After init, a simple free-running scanner writes all 80 characters from
// the framebuffer, looping forever - the LCD holds its own display RAM, so
// continuously rewriting unchanged characters is wasteful but harmless and
// far simpler than change-detection logic.
//////////////////////////////////////////////////////////////////////////////////

module lcd_controller #(
    parameter CLK_FREQ_HZ = 100_000_000
)(
    input clk, rst,

    output [6:0] fb_addr,      // 0..79, linear index into an 80-char framebuffer
    input  [31:0] fb_rdata,     // low byte = ASCII character code for this cell

    output reg RS,
    output reg E,
    output reg [3:0] DB
    );

    // ---- ~1us tick generator ----
    localparam TICK_DIV = (CLK_FREQ_HZ / 1_000_000) - 1;
    reg [31:0] div_cnt;
    reg tick;
    always @(posedge clk) begin
        if (rst) begin
            div_cnt <= 0; tick <= 0;
        end else if (div_cnt == TICK_DIV) begin
            div_cnt <= 0; tick <= 1;
        end else begin
            div_cnt <= div_cnt + 1; tick <= 0;
        end
    end

    // ---- 20x4 DDRAM address mapping ----
    function [6:0] ddram_addr(input [1:0] row, input [4:0] col);
        case (row)
            2'd0: ddram_addr = {2'b00, col};
            2'd1: ddram_addr = 7'h40 + col;
            2'd2: ddram_addr = 7'h14 + col;
            default: ddram_addr = 7'h54 + col;
        endcase
    endfunction

    // ---- power-on init sequence ROM: {RS, nibble[3:0], delay_us[15:0]} ----
    // Standard HD44780 4-bit-mode init: three "function set 8-bit" nibbles
    // (recovery sequence, works regardless of the LCD's current state),
    // then switch to 4-bit, then function set / display off / clear /
    // entry mode / display on.
    localparam NUM_INIT = 9;
    reg [20:0] init_rom [0:NUM_INIT-1];
    initial begin
        init_rom[0] = {1'b0, 4'h3, 16'd4500};  // function set (8-bit) #1, wait 4.5ms
        init_rom[1] = {1'b0, 4'h3, 16'd200};   // function set (8-bit) #2, wait 200us
        init_rom[2] = {1'b0, 4'h3, 16'd200};   // function set (8-bit) #3, wait 200us
        init_rom[3] = {1'b0, 4'h2, 16'd200};   // switch to 4-bit mode
        init_rom[4] = {1'b0, 4'h2, 16'd50};    // function set hi-nibble (4-bit,2-line,5x8)
        init_rom[5] = {1'b0, 4'h8, 16'd50};    // function set lo-nibble (0x28)
        init_rom[6] = {1'b0, 4'h0, 16'd50};    // display off hi-nibble
        // (display off is a single command 0x08 - hi nibble 0x0 handled by
        //  treating every command as two nibble-sends; see RUN_INIT_LO below)
        init_rom[7] = {1'b0, 4'h0, 16'd2000};  // clear display hi-nibble (then lo=0x1, needs ~1.6ms)
        init_rom[8] = {1'b0, 4'h0, 16'd50};    // entry mode / display on handled inline below
    end
    // NOTE: full command bytes need BOTH nibbles - see the paired lo-nibble
    // table below, indexed alongside init_rom.
    reg [3:0] init_lo [0:NUM_INIT-1];
    initial begin
        init_lo[0] = 4'h3; init_lo[1] = 4'h3; init_lo[2] = 4'h3;
        init_lo[3] = 4'h2;                       // 4-bit switch has no separate lo-nibble command
        init_lo[4] = 4'h8;                       // pairs with init_rom[4] hi=0x2 -> 0x28 function set
        init_lo[5] = 4'h8;                       // display off 0x08 lo
        init_lo[6] = 4'h1;                       // clear display 0x01 lo
        init_lo[7] = 4'h6;                       // entry mode 0x06 lo
        init_lo[8] = 4'hC;                       // display on 0x0C lo
    end

    localparam S_RESET      = 0,
               S_INIT_HI    = 1,
               S_INIT_LO    = 2,
               S_INIT_NEXT  = 3,
               S_RUN_ADDR_HI= 4,
               S_RUN_ADDR_LO= 5,
               S_RUN_DATA_HI= 6,
               S_RUN_DATA_LO= 7,
               S_RUN_NEXT   = 8,
               S_E_HIGH     = 9,
               S_E_LOW      = 10,
               S_DELAY      = 11;

    reg [3:0] state, return_state;
    reg [15:0] delay_us;
    reg [3:0] init_idx;

    reg [1:0] cur_row;
    reg [4:0] cur_col;
    reg [6:0] scan_addr;
    assign fb_addr = scan_addr;

    wire [6:0] cur_ddram = ddram_addr(cur_row, cur_col);

    always @(posedge clk) begin
        if (rst) begin
            state <= S_RESET;
            delay_us <= 16'd50000; // 50ms power-on wait
            init_idx <= 0;
            cur_row <= 0; cur_col <= 0; scan_addr <= 0;
            RS <= 0; E <= 0; DB <= 4'b0;
        end else begin
            case (state)

                S_RESET: begin
                    if (tick) begin
                        if (delay_us == 0) state <= S_INIT_HI;
                        else delay_us <= delay_us - 16'd1;
                    end
                end

                // send init_rom[init_idx]'s hi nibble.
                // init_idx 0-2 are the "function set (8-bit)" recovery sends
                // and init_idx 3 is the switch-to-4-bit command: per the
                // HD44780 datasheet these are each a SINGLE nibble (the LCD
                // is still in 8-bit mode for 0-2, and the switch command
                // itself is deliberately one nibble). Only init_idx >= 4
                // (real commands, sent after the interface is truly 4-bit)
                // are two-nibble transfers. Sending a bogus low nibble on
                // init_idx 3 previously formed a stray 0x22 (1-line mode)
                // command that only got overwritten by luck when init_idx 4
                // sent the real 0x28 right after.
                S_INIT_HI: begin
                    RS <= init_rom[init_idx][20];
                    DB <= init_rom[init_idx][19:16];
                    E  <= 1'b1;
                    state <= S_E_HIGH;
                    if (init_idx < 4) begin
                        return_state <= S_DELAY;
                        delay_us <= init_rom[init_idx][15:0];
                    end else begin
                        return_state <= S_INIT_LO;
                    end
                end
                // then its lo nibble (init_idx >= 4 only)
                S_INIT_LO: begin
                    RS <= init_rom[init_idx][20];
                    DB <= init_lo[init_idx];
                    E  <= 1'b1;
                    state <= S_E_HIGH;
                    return_state <= S_DELAY;
                    delay_us <= init_rom[init_idx][15:0];
                end
                S_INIT_NEXT: begin
                    if (init_idx == NUM_INIT-1)
                        state <= S_RUN_ADDR_HI;
                    else begin
                        init_idx <= init_idx + 1;
                        state <= S_INIT_HI;
                    end
                end

                // ---- ongoing scan loop ----
                S_RUN_ADDR_HI: begin
                    RS <= 1'b0;
                    DB <= {1'b1, cur_ddram[6:4]};
                    E  <= 1'b1;
                    state <= S_E_HIGH;
                    return_state <= S_RUN_ADDR_LO;
                end
                S_RUN_ADDR_LO: begin
                    RS <= 1'b0;
                    DB <= cur_ddram[3:0];
                    E  <= 1'b1;
                    state <= S_E_HIGH;
                    return_state <= S_RUN_DATA_HI;
                end
                S_RUN_DATA_HI: begin
                    RS <= 1'b1;
                    DB <= fb_rdata[7:4];
                    E  <= 1'b1;
                    state <= S_E_HIGH;
                    return_state <= S_RUN_DATA_LO;
                end
                S_RUN_DATA_LO: begin
                    RS <= 1'b1;
                    DB <= fb_rdata[3:0];
                    E  <= 1'b1;
                    state <= S_E_HIGH;
                    return_state <= S_RUN_NEXT;
                end
                S_RUN_NEXT: begin
                    if (tick) begin
                        if (cur_col == 19) begin
                            cur_col <= 0;
                            cur_row <= (cur_row == 3) ? 2'd0 : cur_row + 2'd1;
                        end else begin
                            cur_col <= cur_col + 5'd1;
                        end
                        scan_addr <= (scan_addr == 79) ? 7'd0 : scan_addr + 7'd1;
                        state <= S_RUN_ADDR_HI;
                    end
                end

                // ---- shared: pulse E, then either delay (init) or proceed ----
                S_E_HIGH: begin
                    if (tick) begin
                        E <= 1'b0;
                        state <= S_E_LOW;
                    end
                end
                S_E_LOW: begin
                    if (tick) begin
                        state <= return_state;
                    end
                end
                S_DELAY: begin
                    if (tick) begin
                        if (delay_us == 0) state <= S_INIT_NEXT;
                        else delay_us <= delay_us - 16'd1;
                    end
                end

                default: state <= S_RESET;
            endcase
        end
    end
endmodule
