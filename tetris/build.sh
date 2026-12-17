#!/bin/bash
# build.sh - full toolchain, run entirely inside Docker/Colima.
#
# TWO CRITICAL FIXES from the previous version, both found by decoding real
# uploaded output byte-by-byte rather than trusting the build succeeded:
#
# 1. -EL instead of -EB: our hardware's instruction_memory/data_memory read
#    RD = {mem[A+3],mem[A+2],mem[A+1],mem[A]} - i.e. it assumes the LOWEST
#    address holds the LEAST significant byte (little-endian). Every
#    hand-written test program in this whole project used that same byte
#    order. -EB (big-endian) puts the MOST significant byte at the lowest
#    address instead - completely incompatible with our hardware.
#
# 2. .set noreorder: GNU as's default "reorder" mode can silently MOVE an
#    instruction into what a real MIPS chip treats as a jump/branch's delay
#    slot (which executes unconditionally there). Confirmed this actually
#    happened: crt0.s's "ori $sp,$sp,0x1000" got moved into jal's delay
#    slot. Our hardware FLUSHES that slot instead of executing it (zero
#    effective delay slots) - so $sp would never get initialized, and the
#    first function call would corrupt memory. .set noreorder stops as
#    from ever doing this rearrangement.
set -e

docker run -it --rm -v "$(pwd)":/work -w /work ubuntu:22.04 bash -c '
    set -e
    apt-get update -qq
    apt-get install -y -qq gcc-mips-linux-gnu binutils-mips-linux-gnu python3

    echo "=== 1. compile C -> assembly ==="
    mips-linux-gnu-gcc -S -O0 -mips1 -EL \
        -msoft-float -mno-abicalls -fno-pic -G0 \
        -ffreestanding -nostdlib -fno-builtin \
        tetris_baremetal.c -o tetris_baremetal.s

    echo "=== 1b. inject .set noreorder (prevents as from rearranging code around jumps) ==="
    # crt0.s is hand-written (no .module directives) - safe to prepend directly.
    { echo ".set noreorder"; cat crt0.s; } > crt0_safe.s

    # tetris_baremetal.s is gcc-generated and starts with .module fp=... /
    # .module oddspreg directives, which GAS requires to be the FIRST thing
    # in the file (before any code-generating directive, including .set).
    # Prepending .set noreorder above them breaks that -> ".module is not
    # permitted after generating code". Instead, insert it right before the
    # first .ent (function entry) - everything before that is just the
    # header block (.file/.section/.nan/.module/.abicalls/.option/.text),
    # nothing code-generating happens before the first real function.
    awk "
        /^[[:space:]]*\.ent/ && !inserted { print \"\t.set\tnoreorder\"; inserted=1 }
        { print }
        END { if (!inserted) print \"\t.set\tnoreorder\" }
    " tetris_baremetal.s > tetris_baremetal_safe.s

    echo "=== 2. assemble ==="
    mips-linux-gnu-as -EL -msoft-float -o crt0.o crt0_safe.s
    mips-linux-gnu-as -EL -msoft-float -o tetris_baremetal.o tetris_baremetal_safe.s

    echo "=== 3. link ==="
    # ld picks its default emulation (elf32btsmip = big-endian) from the
    # toolchain triple, NOT from the .o files it is given - so even though
    # crt0.o/tetris_baremetal.o are little-endian (-EL at the as step),
    # ld still assumes big-endian unless told otherwise. Force the
    # little-endian MIPS emulation explicitly.
    mips-linux-gnu-ld -EL -m elf32ltsmip -T linker.ld -o tetris.elf crt0.o tetris_baremetal.o

    echo "=== 4. extract sections ==="
    mips-linux-gnu-objcopy -O binary -j .text.start -j .text tetris.elf imem.bin
    mips-linux-gnu-objcopy -O binary -j .rodata -j .data tetris.elf dmem.bin

    echo "=== 5. convert to hex ==="
    python3 bin_to_hex.py imem.bin instruction_memory.hex 4096
    python3 bin_to_hex.py dmem.bin data_memory.hex 4096

    echo "=== 6. repack to word-format hex (one 32-bit word per line) ==="
    # instruction_memory.v / Data_Memory.v load via $readmemh directly into a
    # WORD-addressed array (reg [31:0] mem[0:WORDS-1]) - this is the only
    # synthesis-safe idiom for this core; byte-per-line + byte-packing logic
    # simulates fine but synthesizes into either a flip-flop explosion or a
    # silently-undriven memory.
    python3 -c "
def repack(infile, outfile):
    with open(infile) as f:
        bytes_list = [line.strip() for line in f if line.strip()]
    with open(outfile, \"w\") as f:
        for i in range(0, len(bytes_list), 4):
            b0,b1,b2,b3 = bytes_list[i],bytes_list[i+1],bytes_list[i+2],bytes_list[i+3]
            f.write(b3+b2+b1+b0 + \"\n\")
repack(\"instruction_memory.hex\", \"instruction_memory_words.hex\")
repack(\"data_memory.hex\", \"data_memory_words.hex\")
"

    echo "=== DONE - instruction_memory_words.hex and data_memory_words.hex are ready ==="
    echo "    (these two, NOT the byte-format ones, are what top.v actually loads)"
'
