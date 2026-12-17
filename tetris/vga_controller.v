`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// vga_controller: standard 640x480@60Hz VGA timing.
//
// Runs entirely off the board's single 100MHz clk (no separate pixel-clock
// domain/PLL needed) - internally divides by 4 via a free-running counter
// to get an effective ~25MHz pixel rate, gating h_count/v_count updates with
// a tick enable. Same divide-by-counting-and-gate pattern already used by
// lcd_controller.v elsewhere in this design, so no new clock-domain-crossing
// risk is introduced.
//
// Reads the framebuffer's THIRD independent port (screen_addr/screen_rdata,
// added alongside the existing LCD-connected port) and renders it as a
// scaled-up color grid. The framebuffer stores ASCII bytes (e.g. '.'=0x2E
// for empty, 'O'=0x4F for an occupied cell) in a BOARD_COLS x BOARD_ROWS
// grid (20x4, matching the current LCD-sized layout) - this decodes those
// actual byte values, not a numeric 0-9 code an earlier version of this
// module assumed.
//////////////////////////////////////////////////////////////////////////////////

module vga_controller #(
    parameter FB_STRIDE   = 20,   // framebuffer's real stride (SCREEN_COLS in firmware) -
                                    // used ONLY for address math, not display width
    parameter DISP_COLS   = 10,   // actual playable board width (BOARD_W in firmware) -
                                    // columns FB_STRIDE-DISP_COLS..FB_STRIDE-1 are always
                                    // '.' padding left over from the old LCD's physical
                                    // width and never contain real content, so they're
                                    // skipped entirely rather than wasting screen space
    parameter BOARD_ROWS  = 12,   // matches the new 240-cell framebuffer (FB_CELLS/FB_STRIDE) -
                                    // grown from 4 to give pieces real room to fall on VGA
    parameter CELL_PX_X   = 40,   // 10*40=400 (leaves side margins, square cells)
    parameter CELL_PX_Y   = 40,   // 12*40=480 (fills the full screen height exactly)
    parameter BOARD_X0    = 120,  // (640-400)/2, centers the board horizontally
    parameter BOARD_Y0    = 0     // no vertical margin needed, board fills full height
)(
    input clk, rst,

    output hsync, vsync,
    output [3:0] red, green, blue,
    output video_active,

    output [$clog2(FB_STRIDE*BOARD_ROWS)-1:0] screen_addr,
    input  [31:0] screen_rdata
    );

    // ---- divide-by-4 tick enable (100MHz -> ~25MHz effective) ----
    reg [1:0] div_cnt = 0;
    wire pixel_tick = (div_cnt == 2'd3);
    always @(posedge clk) begin
        if (rst) div_cnt <= 0;
        else     div_cnt <= div_cnt + 1;
    end

    // ---- standard 640x480@60Hz timing (in pixel_tick units) ----
    localparam H_VISIBLE = 640, H_FRONT = 16, H_SYNC = 96, H_BACK = 48;
    localparam H_TOTAL   = H_VISIBLE + H_FRONT + H_SYNC + H_BACK;   // 800

    localparam V_VISIBLE = 480, V_FRONT = 10, V_SYNC = 2, V_BACK = 33;
    localparam V_TOTAL   = V_VISIBLE + V_FRONT + V_SYNC + V_BACK;   // 525

    reg [9:0] h_count;
    reg [9:0] v_count;

    always @(posedge clk) begin
        if (rst) begin
            h_count <= 0;
            v_count <= 0;
        end else if (pixel_tick) begin
            if (h_count == H_TOTAL-1) begin
                h_count <= 0;
                v_count <= (v_count == V_TOTAL-1) ? 0 : v_count + 1;
            end else begin
                h_count <= h_count + 1;
            end
        end
    end

    assign hsync = ~((h_count >= H_VISIBLE+H_FRONT) && (h_count < H_VISIBLE+H_FRONT+H_SYNC));
    assign vsync = ~((v_count >= V_VISIBLE+V_FRONT) && (v_count < V_VISIBLE+V_FRONT+V_SYNC));

    assign video_active = (h_count < H_VISIBLE) && (v_count < V_VISIBLE);

    // ---- map current pixel to a board cell (if inside the board region) ----
    wire signed [10:0] px = h_count - BOARD_X0;
    wire signed [10:0] py = v_count - BOARD_Y0;

    wire in_board = video_active &&
                    (px >= 0) && (px < DISP_COLS*CELL_PX_X) &&
                    (py >= 0) && (py < BOARD_ROWS*CELL_PX_Y);

    wire [$clog2(DISP_COLS)-1:0] cell_col = px / CELL_PX_X;
    wire [$clog2(BOARD_ROWS)-1:0] cell_row = py / CELL_PX_Y;

    // address math uses the REAL framebuffer stride (20), even though only
    // the first DISP_COLS (10) of each row are ever rendered on screen
    assign screen_addr = in_board ? (cell_row * FB_STRIDE + cell_col) : 0;

    // ---- decode the actual ASCII byte the firmware writes ----
    // render() uses two different characters for two different states:
    //   '#' (0x23) = a locked/settled cell (board[] != 0)
    //   'O' (0x4F) = the currently-falling piece's cells (drawn separately,
    //                overlaid on top of the locked board each frame)
    // An earlier version of this decode only recognized 'O', so locked
    // pieces (rendered as '#') were indistinguishable from empty ('.')
    // background - they'd render correctly while falling, then silently
    // vanish the instant they locked. Both are now treated as occupied,
    // with different colors so the active piece still stands out from the
    // settled stack, matching how a real Tetris board reads visually.
    localparam [7:0] CHAR_EMPTY  = 8'h2E;  // '.'
    localparam [7:0] CHAR_LOCKED = 8'h23;  // '#'
    localparam [7:0] CHAR_FALLING = 8'h4F; // 'O'

    reg [3:0] r,g,b;
    always @(*) begin
        if (!in_board) begin
            r=0; g=0; b=0;                              // outside the board: black
        end else if (screen_rdata[7:0] == CHAR_FALLING) begin
            r=4'h0; g=4'hC; b=4'hF;                      // active falling piece: cyan
        end else if (screen_rdata[7:0] == CHAR_LOCKED) begin
            r=4'h4; g=4'h4; b=4'hF;                      // locked/settled stack: blue
        end else begin
            r=4'h2; g=4'h2; b=4'h2;                      // empty ('.' or unwritten): dark grey
        end
    end
    assign red=r; assign green=g; assign blue=b;

endmodule
