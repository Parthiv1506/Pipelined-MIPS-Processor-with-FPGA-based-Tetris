/* crt0.s - minimal bare-metal startup for our MIPS core.
 *
 * On reset, PC = 0 and every register (including $sp) = 0. main() and
 * every function it calls will do "addiu $sp,$sp,-N" immediately - if $sp
 * is still 0 at that point, that computes a huge wrapped-around address and
 * corrupts memory on the very first function call. This MUST run first,
 * and MUST be linked at address 0 (enforced by placing it in .text.start,
 * which linker.ld places first).
 */

    .section .text.start
    .globl _start

_start:
    lui   $sp, 0x0000
    ori   $sp, $sp, 0x1000      /* $sp = 0x1000 = top of the 4KB RAM region -
                                    MUST match linker.ld's DMEM LENGTH exactly */
    jal   main
    nop                          /* zero effective delay slots on our core, but
                                    harmless to include for portability/clarity */

_halt:
    beq   $0, $0, _halt          /* bare-metal has nowhere to return to - spin */
    nop
