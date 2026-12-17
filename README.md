# MIPS

A from-scratch implementation of a 32-bit MIPS processor in Verilog, built in two versions:

- **`rtl/`** — a single-cycle core (`core`): one instruction fetched, decoded, executed, and retired per clock cycle.
- **`pipelined/`** — a 5-stage pipelined core (`core_pipe`): IF → ID → EX → MEM → WB, with forwarding and hazard handling so it produces the exact same architectural results as the single-cycle core, just faster.

Both cores implement the same subset of the classic MIPS instruction set and share the same instruction/data memory interface, which makes it easy to run the same program on either one and compare cycle counts.

On top of that, **`tetris/`** takes the pipelined core out of simulation entirely and puts it to work: it's the compute engine driving a real, playable Tetris implementation running live on a Basys3 FPGA, with hand-written bare-metal C firmware, VGA video output, and physical button input.

## Demo

<!-- Video lives at demo/tetris_demo.mp4 - update the filename below if it differs -->
<video src="demo/tetris_demo.mp4" controls width="720">
  Your browser doesn't support inline video - see <a href="demo/">the demo folder</a> directly.
</video>

Tetris running on real Basys3 hardware: a 5-stage pipelined MIPS core executing hand-written C firmware, rendering a live, playable game over VGA with physical button input.

## Instruction set

| Instruction | Type | Notes |
|---|---|---|
| `add` | R | `$d = $s + $t` |
| `sub` | R | `$d = $s - $t` |
| `and` | R | `$d = $s & $t` |
| `or`  | R | `$d = $s \| $t` |
| `slt` | R | `$d = ($s < $t) ? 1 : 0` (signed) |
| `addi` | I | `$t = $s + sign_ext(imm)` |
| `lw` | I | `$t = MEM[$s + sign_ext(imm)]` |
| `sw` | I | `MEM[$s + sign_ext(imm)] = $t` |
| `beq` | I | branch if `$s == $t` |
| `j` | J | unconditional jump |

The ALU control logic and opcode decoding live in `ALU_Control_Unit.v` / `op_decoder.v`, so extending the ISA mostly means adding cases there plus (for the pipelined core) wiring any new control signals through the pipeline registers.

## Repository layout

```
MIPS-main/
├── rtl/                     # Single-cycle core
│   ├── core.v                   # Top-level datapath: fetch, decode, execute, mem, writeback
│   ├── op_decoder.v             # Main control unit (opcode -> control signals)
│   ├── ALU_Control_Unit.v       # ALUOp + funct -> ALU operation
│   ├── ALU.v                    # ALU + branch comparator
│   ├── register_file.v          # 32 x 32-bit register file, $0 hardwired to 0
│   ├── instruction_memory.v     # ROM, loaded from a hex file via $readmemh
│   └── Data_Memory.v            # Byte-addressable data RAM
│
├── pipelined/                # 5-stage pipelined core
│   ├── core.v                   # Top-level pipelined datapath (module core_pipe)
│   ├── IF_ID_reg.v               # Pipeline register: Fetch -> Decode
│   ├── ID_EX_reg.v               # Pipeline register: Decode -> Execute
│   ├── EX_MEM_reg.v              # Pipeline register: Execute -> Memory
│   ├── MEM_WB_reg.v              # Pipeline register: Memory -> Writeback
│   ├── forwarding_unit.v         # EX/MEM and MEM/WB -> EX forwarding (RAW hazards)
│   ├── hazard_detection_unit.v   # Load-use hazard detection (inserts a stall/bubble)
│   ├── op_decoder.v, ALU_Control_Unit.v, ALU.v, register_file.v,
│   │   instruction_memory.v, Data_Memory.v   # same roles as in rtl/
│
├── tb/
│   ├── tb_core.v                # Unit test for the single-cycle core against a small hand-written program
│   ├── tb_compare.v             # Runs the SAME program on both cores side by side
│   ├── prog.hex                 # Program used by tb_core.v
│   ├── prog_matmul_nonop.hex    # A real 2x2 matrix-multiply program (hazard-free baseline)
│   ├── prog_arraysum_loop.hex   # An array-sum loop program (load-use stall + branch/jump flush every iteration)
│   └── mini_asm.py              # Tiny hand-rolled assembler used to generate the .hex test programs
│
├── tetris/                   # Pipelined core deployed to real Basys3 FPGA hardware
│   ├── core.v                    # core_pipe, wired into the full SoC below
│   ├── top.v                      # Top-level: CPU + peripherals + board I/O
│   ├── mem_io.v                    # Memory-mapped I/O: framebuffer, buttons, cycle-counter timer
│   ├── framebuffer.v                # Multi-port game-state buffer, shared by VGA and (originally) an LCD
│   ├── vga_controller.v              # 640x480 VGA timing + framebuffer-to-pixel rendering
│   ├── lcd_controller.v               # HD44780 character-LCD driver (early display path, superseded by VGA)
│   ├── button_debounce.v               # Debounces the board's physical push-buttons
│   ├── input_sync.v                     # Metastability synchronizer for async board inputs
│   ├── cycle_counter.v                   # Free-running hardware cycle counter (drives exact-millisecond firmware timing)
│   ├── instruction_memory.v, Data_Memory.v, op_decoder.v, ALU.v,
│   │   ALU_Control_Unit.v, register_file.v, forwarding_unit.v,
│   │   hazard_detection_unit.v, IF_ID_reg.v, ID_EX_reg.v,
│   │   EX_MEM_reg.v, MEM_WB_reg.v      # same pipelined core as pipelined/, wired to the SoC above
│   ├── instruction_memory_words.hex, data_memory_words.hex   # Compiled Tetris firmware
│   └── constraints.xdc                    # Basys3 pin constraints (clock, buttons, VGA)
│
├── demo/
│   └── tetris_demo.mp4        # Video of Tetris running live on the Basys3
│
└── LICENSE
```

## Pipelined core: hazard handling

The pipelined core (`core_pipe` in `pipelined/core.v`) is functionally equivalent to the single-cycle core but adds the machinery needed to keep a 5-stage pipeline correct:

- **Data forwarding** (`forwarding_unit.v`): results from the EX/MEM and MEM/WB pipeline stages are forwarded back into the EX stage's ALU inputs, resolving most RAW (read-after-write) hazards without stalling. Forwarding is applied *before* the immediate-vs-register mux, so it never corrupts an instruction that actually wants an immediate operand.
- **Load-use stalls** (`hazard_detection_unit.v`): a `lw` immediately followed by an instruction that needs the loaded value can't be resolved by forwarding alone (the data isn't available until MEM), so the pipeline detects this and inserts a single-cycle stall/bubble.
- **Branch/jump flushing**: `beq` resolves in EX and `j` resolves in ID. Either one flushes the wrong-path instruction(s) already fetched behind it (IF/ID and, for branches, ID/EX are squashed) instead of relying on manually placed NOPs/delay slots.

## Simulation

Both cores are plain synthesizable Verilog and can be simulated with any standard simulator, e.g. [Icarus Verilog](http://iverilog.icarus.com/):

```bash
# Single-cycle core against tb/prog.hex
cd tb
iverilog -o sim_core tb_core.v ../rtl/*.v
vvp sim_core

# Single-cycle vs. pipelined core side-by-side
iverilog -o sim_compare tb_compare.v ../rtl/*.v ../pipelined/*.v
vvp sim_compare
```

`tb_core.v` runs a short hand-assembled program (`prog.hex`) covering `addi`, `add`, `sub`, `lw`, `and`, `or`, `slt`, and `beq`, and checks the final register file contents against expected values.

`tb_compare.v` runs two different hand-assembled programs on the single-cycle and pipelined cores simultaneously, sharing one clock, and reports functional correctness, cycles to completion, CPI, IPC, stall/flush cycle counts, forwarding activity, and an estimated speedup once realistic per-stage clock periods are taken into account (single-cycle's critical path spans all 5 logical stages, the pipeline's is ~1 stage):

- **`prog_matmul_nonop.hex`** — a real 2x2 matrix multiply, computed via repeated `add`s (no shortcuts). Straight-line code with zero data or control hazards: the pipeline's best case.
- **`prog_arraysum_loop.hex`** — sums a 4-element array via a real loop, with a `lw` immediately followed by its use (load-use stall, every iteration) and a taken backward jump/branch (control-hazard flush, every iteration): the pipeline's realistic case, and the one that actually exercises the stall/flush logic.

Results below were cross-validated in both Icarus Verilog and Xilinx Vivado's simulator (XSim), producing identical numbers in both.

### Results

| Metric | `matmul` (hazard-free) | `arraysum_loop` (hazard-dense) |
|---|---:|---:|
| Correctness | PASS (both cores) | PASS (both cores) |
| Cycles — single-cycle / pipelined | 39 / 43 | 30 / 41 |
| CPI — single-cycle / pipelined | 0.975 / 1.075 | 0.882 / 1.206 |
| IPC — single-cycle / pipelined | 1.026 / 0.930 | 1.133 / 0.829 |
| Stall cycles (load-use) | 0 | 4 |
| Flush cycles (branch/jump) | 0 | 3 |
| Forwarding-active cycles | 37.2% | 34.1% |
| Pipeline cycle overhead vs. single-cycle | 1.10x | 1.37x |
| Estimated latency speedup (realistic clock periods)\* | 4.53x | 3.66x |

\* Assumes single-cycle's critical path spans all 5 logical stages in one clock period (~5T) versus ~1 balanced stage per cycle for the pipeline (~T) — i.e. the pipeline's real advantage is a shorter achievable clock period, not fewer cycles.

The headline result: pipeline overhead scales with **hazard density**, not program size — 10% more cycles than single-cycle on hazard-free code, 37% more on code that stalls/flushes every iteration. Even at that worst-case hazard density, the pipeline still wins decisively on real (clock-period-adjusted) latency, because its critical path is a fraction of single-cycle's.

## Tetris on real hardware (`tetris/`)

The pipelined core also runs as the CPU inside a complete, working game console on a Digilent Basys3 (Xilinx Artix-7):

- **Firmware**: a bare-metal Tetris implementation in C (no OS), compiled with a MIPS cross-toolchain and loaded directly into instruction/data memory.
- **Memory-mapped I/O** (`mem_io.v`): a shared framebuffer, a debounced button input register, and a free-running hardware cycle-counter the firmware reads directly for exact, hardware-timed millisecond delays (no cycle-counting guesswork).
- **VGA output** (`vga_controller.v`): renders the live game state to a real monitor at 640x480, reading the framebuffer through its own independent port so it never contends with the CPU.
- **Verified on real silicon**: synthesized, placed, routed, and programmed onto actual Basys3 hardware — not just simulated.

See [Demo](#demo) above.

## Notes / design decisions

- Instruction and data memories are simple byte-addressable arrays (1024 bytes each by default) in `rtl/`/`pipelined/`, sized and initialized via Verilog parameters — easy to resize or repoint at a different program file. The `tetris/` memories are word-addressed instead (`$readmemh` loading a word-per-line hex file directly), which is what actually lets Vivado map them onto real Block RAM/Distributed RAM rather than exploding into raw flip-flops.
- The register file uses synchronous writes / asynchronous reads, and register `$0` is hardwired to zero.
- PC-relative branch and jump targets are computed from the registered PC that was actually used to fetch the instruction (not a value that would create a combinational feedback loop), so both cores compute branch/jump targets the same way.
- The pipelined core gives branch resolution (EX stage) priority over any jump instruction still in-flight in ID when computing the next PC — without this, a taken branch coinciding with a soon-to-be-flushed jump could let the wrong-path jump's target win, silently corrupting control flow. Found via `prog_arraysum_loop.hex`, which is the only test program exercising both hazards in the same cycle.

## License

Distributed under the terms of the [MIT License](LICENSE).
