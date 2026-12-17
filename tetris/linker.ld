/* linker.ld - matches our core's actual memory layout:
 *   - instruction_memory and data_memory are SEPARATE physical memories,
 *     each independently addressed starting at 0 (Harvard architecture).
 *
 * CRITICAL FIX from the previous version: DMEM's VMA (the address the
 * COMPILED CODE actually uses, via %hi()/%lo() - what "board", "shapes"
 * etc. resolve to at runtime) must be 0x00000000, matching real hardware.
 * An earlier version of this script moved DMEM's whole region to
 * 0x00010000 to dodge ld's overlap complaint - but that changes the VMA
 * too, meaning every global-variable access in the compiled program would
 * have computed an address far outside our real 4096-byte RAM. objcopy
 * only extracts raw bytes; it does NOT rewrite addresses already baked
 * into instructions at link time - so that version would have silently
 * produced a program that reads/writes garbage, not because of a CPU bug,
 * but because of wrong addresses handed out by the linker.
 *
 * The correct fix: separate VMA (what the code thinks the address is) from
 * LMA (purely a linker bookkeeping address for the "flat init image").
 * `> DMEM AT> LMA_BOOKKEEPING` keeps VMA at DMEM's real 0x0-based origin
 * while giving ld a distinct, non-overlapping LMA for its internal layout.
 * objcopy -O binary lays out its output by LMA (exactly the intended
 * behavior for an initial-content image), so the extracted file's byte 0
 * still correctly represents real hardware address 0.
 */

MEMORY
{
    IMEM (rx)  : ORIGIN = 0x00000000, LENGTH = 4096
    DMEM (rw)  : ORIGIN = 0x00000000, LENGTH = 4096

    /* LMA-only bookkeeping region - never reaches real hardware, exists
     * purely so ld doesn't see IMEM's and DMEM's content as colliding. */
    LMA_BOOKKEEPING (r) : ORIGIN = 0x00020000, LENGTH = 4096
}

ENTRY(_start)

SECTIONS
{
    /* crt0's _start MUST land at address 0 - .text.start is placed first,
     * before any wildcard *(.text*) picks up the compiler's output. */
    .text : {
        *(.text.start)
        *(.text*)
    } > IMEM

    /* Everything the CPU reads/writes via lw/sw (not fetched as code) goes
     * in DMEM - this includes const arrays like shapes[], even though C
     * calls them "read-only": that's a language-level restriction, not a
     * hardware one - our CPU can only lw/sw from DMEM, never from IMEM.
     * VMA stays in DMEM (real, 0x0-based); LMA goes to the bookkeeping
     * region so ld doesn't complain about overlapping with .text. */
    .rodata : { *(.rodata*) } > DMEM AT> LMA_BOOKKEEPING
    .data   : { *(.data*)   } > DMEM AT> LMA_BOOKKEEPING

    /* .bss (uninitialized globals, e.g. board[]) - reserves VMA address
     * space but needs no file content: our hardware zeros all of RAM at
     * time 0 whenever no MEM_FILE content is provided for a given address,
     * so there's nothing to explicitly initialize here. NOLOAD tells ld
     * this section has no bytes to place anywhere, avoiding any LMA
     * bookkeeping conflict for it too. */
    .bss (NOLOAD) : { *(.bss*) *(COMMON) } > DMEM

    /* Discard anything else the compiler might emit that we have no use
     * for in a freestanding target (debug info, comments, etc.) */
    /DISCARD/ : { *(.comment) *(.note*) *(.MIPS.abiflags) }
}
