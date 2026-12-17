#!/usr/bin/env python3
"""
bin_to_hex.py - convert a raw binary file to the hex-per-line text format
our instruction_memory.v / Data_Memory.v load via $readmemh.

Usage:
    python3 bin_to_hex.py input.bin output.hex [size_in_bytes]

If size_in_bytes is given, the output is zero-padded (or truncated with an
error, never silently truncated) to exactly that many bytes - matching
whatever MEM_SIZE the target hardware module was instantiated with.
"""
import sys

def main():
    if len(sys.argv) < 3:
        print(__doc__)
        sys.exit(1)

    in_path = sys.argv[1]
    out_path = sys.argv[2]
    target_size = int(sys.argv[3]) if len(sys.argv) > 3 else None

    with open(in_path, "rb") as f:
        data = f.read()

    if target_size is not None:
        if len(data) > target_size:
            print(f"ERROR: {in_path} is {len(data)} bytes, exceeds target "
                  f"size {target_size}. Refusing to silently truncate - "
                  f"increase the target memory's size or shrink the program.")
            sys.exit(1)
        data = data + bytes(target_size - len(data))  # zero-pad

    with open(out_path, "w") as f:
        for byte in data:
            f.write(f"{byte:02x}\n")

    print(f"{in_path} ({len(data)} bytes) -> {out_path}")

if __name__ == "__main__":
    main()
