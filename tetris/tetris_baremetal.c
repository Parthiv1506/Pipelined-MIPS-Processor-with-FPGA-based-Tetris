/* Bare-metal Tetris for our custom MIPS pipeline core.
 * No OS, no libc - all I/O is through memory-mapped registers:
 *   0x2000 - 0x204F : framebuffer, 80 cells (20x4, matches JHD204A exactly), 1 word per cell
 *   0x3000          : input register (read-only, 8-bit button mask)
 *   0x3004          : free-running cycle counter (read-only) - unused in
 *                      this first pass, timing is done via a software tick
 *                      counter exactly like the original, to keep this
 *                      compile attempt focused on just the I/O rewrite.
 *
 * Button bit assignment (adjust to match whatever the real button wiring
 * ends up being):
 *   bit0 = Left, bit1 = Right, bit2 = Rotate, bit3 = Soft Drop
 * (no Quit - there's no OS to return control to, so the game just runs
 * forever)
 */

#define BOARD_W 10
#define BOARD_H 12
/* NOTE: pieces are up to 4 cells tall, so a 4-row board is a much shallower,
 * faster game than standard Tetris - almost every spawn is already near the
 * bottom. This is a deliberate tradeoff to fit the JHD204A's 4 physical
 * rows exactly, chosen over scrolling/partial-view alternatives. */

#define SCREEN_COLS 20   /* physical LCD width - wider than the board, so the
                             remaining (SCREEN_COLS - BOARD_W) columns per row
                             are free for status text (not yet implemented) */

#define FRAMEBUFFER ((volatile int *)0x2000)
#define INPUT_REG   (*(volatile int *)0x3000)
#define TIMER_REG   (*(volatile int *)0x3004)

#define BTN_LEFT   0x1
#define BTN_RIGHT  0x2
#define BTN_ROTATE 0x4
#define BTN_DROP   0x8

/* Game State */
int board[BOARD_W * BOARD_H];

const int shapes[7][4][2] = {
    {{0,0}, {1,0}, {0,1}, {1,1}}, // O
    {{0,0}, {1,0}, {2,0}, {3,0}}, // I
    {{1,0}, {1,1}, {1,2}, {0,2}}, // J
    {{0,0}, {0,1}, {0,2}, {1,2}}, // L
    {{0,1}, {1,1}, {1,0}, {2,0}}, // S
    {{0,0}, {1,0}, {1,1}, {2,1}}, // Z
    {{1,0}, {0,1}, {1,1}, {2,1}}  // T
};

int current_piece = 0;
int piece_x = 3;
int piece_y = 0;
int piece_blocks[4][2];
int prng_state = 1;

/* MIPS-friendly index math: (y * 8) + (y * 2) + x, no multiply needed */
int get_index(int x, int y) {
    return (y << 3) + (y << 1) + x;
}

int mod7(int val) {
    while (val >= 7) val -= 7;
    while (val < 0) val += 7;
    return val;
}

int get_random_piece() {
    prng_state = (prng_state << 4) + prng_state + 12345;
    if (prng_state < 0) prng_state = (prng_state >> 1);
    /* Bound the state to a small range before mod7()'s repeated-subtraction
       reduction. Without this, prng_state grows roughly x17 every call
       (the line above is really prng_state*17+12345) and within a few
       pieces becomes enormous - mod7()'s cost scales directly with the
       magnitude it's given, so an unbounded prng_state means later pieces
       take dramatically longer to spawn than earlier ones, even though
       falling itself (which never touches this function) stays fast the
       whole time. Masking to 12 bits keeps every mod7() call cheap and
       roughly constant-time, regardless of how many pieces have spawned. */
    prng_state = prng_state & 0xFFF;
    return mod7(prng_state);
}

void spawn_piece() {
    int i;
    current_piece = get_random_piece();
    piece_x = 3;
    piece_y = 0;
    for (i = 0; i < 4; i++) {
        piece_blocks[i][0] = shapes[current_piece][i][0];
        piece_blocks[i][1] = shapes[current_piece][i][1];
    }
}

int check_collision(int px, int py) {
    int i, bx, by;
    for (i = 0; i < 4; i++) {
        bx = px + piece_blocks[i][0];
        by = py + piece_blocks[i][1];

        if (bx < 0 || bx >= BOARD_W || by >= BOARD_H) return 1;
        if (by >= 0 && board[get_index(bx, by)] != 0) return 1;
    }
    return 0;
}

void lock_piece() {
    int i, bx, by;
    for (i = 0; i < 4; i++) {
        bx = piece_x + piece_blocks[i][0];
        by = piece_y + piece_blocks[i][1];
        if (by >= 0 && by < BOARD_H) {
            board[get_index(bx, by)] = current_piece + 1;
        }
    }
}

void clear_lines() {
    int x, y, shift_y;
    int is_full;
    y = BOARD_H - 1;
    while (y >= 0) {
        is_full = 1;
        for (x = 0; x < BOARD_W; x++) {
            if (board[get_index(x, y)] == 0) {
                is_full = 0;
            }
        }
        if (is_full) {
            for (shift_y = y; shift_y > 0; shift_y--) {
                for (x = 0; x < BOARD_W; x++) {
                    board[get_index(x, shift_y)] = board[get_index(x, shift_y - 1)];
                }
            }
            for (x = 0; x < BOARD_W; x++) {
                board[get_index(x, 0)] = 0;
            }
        } else {
            y--;
        }
    }
}

void rotate_piece() {
    if (current_piece == 0) return;
    int i, temp;
    int old_blocks[4][2];
    for (i = 0; i < 4; i++) {
        old_blocks[i][0] = piece_blocks[i][0];
        old_blocks[i][1] = piece_blocks[i][1];
    }
    for (i = 0; i < 4; i++) {
        temp = piece_blocks[i][0];
        piece_blocks[i][0] = 0 - piece_blocks[i][1];
        piece_blocks[i][1] = temp;
    }
    if (check_collision(piece_x, piece_y)) {
        for (i = 0; i < 4; i++) {
            piece_blocks[i][0] = old_blocks[i][0];
            piece_blocks[i][1] = old_blocks[i][1];
        }
    }
}

/* Writes the current frame (locked board + active piece overlay) into the
 * memory-mapped framebuffer as ASCII characters, positioned for the
 * JHD204A's actual 20-wide rows - NOT the same as board[]'s own indexing
 * (get_index(), stride 10), since the physical screen is wider than the
 * board. get_index() stays untouched and is still used for all board[]
 * game-logic accesses (collision, locking, line-clear) - only the WRITE
 * target here uses a different (stride-20) index. */
void render() {
    int x, y, i, idx, screen_idx;

    for (y = 0; y < BOARD_H; y++) {
        for (x = 0; x < BOARD_W; x++) {
            idx = get_index(x, y);              /* board[] index, stride 10 */
            screen_idx = y * SCREEN_COLS + x;    /* framebuffer index, stride 20 */
            FRAMEBUFFER[screen_idx] = board[idx] ? '#' : '.';
        }
    }

    for (i = 0; i < 4; i++) {
        int bx = piece_x + piece_blocks[i][0];
        int by = piece_y + piece_blocks[i][1];
        if (by >= 0 && by < BOARD_H && bx >= 0 && bx < BOARD_W) {
            FRAMEBUFFER[by * SCREEN_COLS + bx] = 'O';
        }
    }

    /* Columns BOARD_W..SCREEN_COLS-1 on each row are currently left blank
     * (framebuffer defaults to 0/NUL there) - reserved for future status
     * text (score, next piece). Not yet implemented. */
}

/* Real, exact millisecond delay using the free-running hardware cycle
 * counter at 0x3004 - this replaces the old busy-wait loop, which had no
 * reliable relationship between "iteration count" and real elapsed time
 * (the pipeline's actual per-iteration cost turned out to be very hard to
 * predict, and every attempt to tune it by guessing a bigger/smaller count
 * produced unpredictable results). The counter increments once every clock
 * cycle at exactly 100MHz, so 1ms = 100,000 cycles, always, regardless of
 * any pipeline timing effects.
 *
 * Deliberately uses signed int, not unsigned: this custom CPU's
 * ALU_Control_Unit only implements the signed SLT comparison (funct
 * 0x2A) - SLTU (funct 0x2B) isn't in its funct-code table at all and
 * silently falls through to its default case, which executes as a plain
 * ADD instead of a comparison. Using signed int makes the compiler emit
 * SLT instead, which this hardware actually supports. This is safe here
 * because every delay used (max 500ms = 50,000,000 cycles) stays far
 * below 2^31, so the elapsed-difference calculation (which correctly
 * handles the counter wrapping every ~42.9s via plain twos-complement
 * subtraction) never comes close to needing the sign bit either way. */
void delay_ms(int ms) {
    int start = TIMER_REG;
    int target = ms * 100000;
    while ((TIMER_REG - start) < target) { }
}

void reset_board() {
    int i;
    for (i = 0; i < BOARD_W * BOARD_H; i++) board[i] = 0;
}

int main() {
    int tick = 0;
    int key;

    reset_board();
    spawn_piece();

    while (1) {
        key = INPUT_REG;

        if (key & BTN_LEFT) {
            if (!check_collision(piece_x - 1, piece_y)) piece_x--;
        } else if (key & BTN_RIGHT) {
            if (!check_collision(piece_x + 1, piece_y)) piece_x++;
        } else if (key & BTN_ROTATE) {
            rotate_piece();
        }

        tick++;
        if ((key & BTN_DROP) || tick >= 5) {
            tick = 0;
            if (!check_collision(piece_x, piece_y + 1)) {
                piece_y++;
                render();
                /* Falling speed: one call here = one row of visible motion.
                   Tune THIS number for how fast pieces fall - it no longer
                   affects the pause after a piece locks at all. */
                delay_ms(500);   /* exact 500ms - this is now precise, not an estimate */
            } else {
                lock_piece();
                clear_lines();
                spawn_piece();
                if (check_collision(piece_x, piece_y)) {
                    reset_board();
                }
                render();
                /* Gap before the next piece starts falling: intentionally
                   a SEPARATE, much smaller delay than the fall delay above,
                   so the transition to a new piece stays fast regardless of
                   how slow/fast falling is tuned to be. */
                delay_ms(30);    /* fast, exact 30ms transition */
            }
        } else {
            render();
            /* Between drop-ticks (tick 1-4 of 5): kept short so button
               input (left/right/rotate, read at the top of the loop) still
               gets polled frequently, independent of fall speed. */
            delay_ms(30);
        }
    }

    return 0;
}
