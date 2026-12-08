# FIFO-Based 16-bit RTL Calculator in SystemVerilog

A 16-bit calculator in synthesizable SystemVerilog. A nine-operation ALU writes every result into an 8-entry FIFO. Two multiplexers let the ALU read its next operands either from the external inputs or back from the FIFO.

The design was verified in QuestaSim with a self-checking directed testbench of 18 checks. It was synthesized in Quartus Prime for an Intel Cyclone V FPGA, where it uses 103 ALMs and meets timing at **74.99 MHz**.

![Datapath](docs/images/architecture.png)

## Highlights

| | |
|---|---|
| ALU | 9 operations, 4-bit opcode, 16-bit operands |
| FIFO | 8 entries x 16 bits, circular buffer, count-based full/empty |
| Verification | 18 directed, self-checking checks (QuestaSim) |
| Device | Cyclone V `5CGXFC7C7F23C8` |
| Resources | 103 ALMs (< 1%), 50 registers, 128 memory bits, 1 DSP block |
| Timing | 14 ns clock: setup slack +0.665 ns, hold slack +0.529 ns, Fmax 74.99 MHz |

## Architecture

```mermaid
flowchart LR
    inData[/"data1, data2"/] --> mux
    inSel[/"selA, selB"/] --> mux
    mux{"Operand MUXes"} --> alu
    inOp[/"operand, start"/] --> alu
    alu["ALU"] --> out[["dataout"]]
    alu --> fifo["FIFO (8 x 16)"]
    inFifo[/"pop, reset"/] --> fifo
    fifo == "re-fed" ==> mux
```

| Module | File | Type | Role |
|---|---|---|---|
| `calculator_main` | `rtl/top.sv` | Top level | Operand MUXes; connects the ALU result to `dataout` and the FIFO input; ALU `done` drives the FIFO push |
| `alu` | `rtl/alu.sv` | Combinational (`always_comb`) | Nine operations selected by a 4-bit opcode, with a `start`/`done` handshake |
| `fifo` | `rtl/register.sv` | Sequential (`always_ff`) | 8-entry circular buffer with `head`/`tail` pointers, a 4-bit `count`, and an asynchronous active-high reset |

### Top-level ports

| Signal | Dir | Width | Description |
|---|---|---|---|
| `clk` | in | 1 | System clock |
| `reset` | in | 1 | Active-high asynchronous reset for the FIFO |
| `start` | in | 1 | Starts an ALU operation |
| `operand` | in | 4 | Opcode (see table below) |
| `data1`, `data2` | in | 16 | External operands |
| `selA`, `selB` | in | 1 | MUX selects: `0` = `data1`/`data2`, `1` = FIFO output |
| `pop` | in | 1 | Removes the oldest FIFO entry |
| `sel` | in | 1 | Declared but not used in this version |
| `dataout` | out | 16 | ALU result |

### ALU opcode map

| Opcode | Operation | Result |
|---|---|---|
| `0000` | ADD | `A + B` |
| `0001` | SUB | `A - B` |
| `0010` | MUL | `A * B` (truncated to 16 bits) |
| `0011` | AND | `A & B` |
| `0100` | OR | `A \| B` |
| `0101` | XOR | `A ^ B` |
| `0110` | NOT | `~A` |
| `0111` | SHR | `A >> 1` |
| `1000` | SHL | `A << 1` |
| `1001`-`1111` | default | `0` |

### FIFO

![FIFO circular buffer](docs/images/fifo_circular_buffer.png)

`tail` points to the next write slot and `head` to the oldest entry, which is always visible on `FIFO_OUT`. Both pointers are 3 bits and wrap from 7 to 0. `count` is 4 bits so it can hold 0 to 8: the FIFO is full when `count == 8` and empty when `count == 0`. A push to a full FIFO or a pop from an empty one is ignored.

## Verification

The directed, self-checking testbench (`tb/tb_calculator.sv`) runs 18 checks in four groups:

| Group | Checks |
|---|---|
| Arithmetic | `10 + 5`, `0 + 0`, `0xFFFF + 1` (overflow), `20 - 8`, `15 - 15`, `0 - 1` (underflow) |
| Logic and shift | `0xFF00 & 0x0FF0`, `0xFF00 \| 0x00FF`, `0xAAAA ^ 0x5555`, `0xABCD ^ 0xABCD`, SHR `0xF0F0`, SHL `0x0F0F` |
| FIFO | push of 300 (`100 + 200`), read `300 - 50 = 250` with operand A taken from the FIFO (`selA = 1`), pop |
| Edge cases | reset during an operation, `0xFFFF & 0xFFFF`, `0 \| 0` |

How it works:

- Every check compares a value with `===`, so an `X` or `Z` result can never count as a pass.
- ALU checks raise `start`, check `dataout`, and drop `start` again before the next rising clock edge, so they do not push into the FIFO.
- The FIFO checks start from a freshly reset FIFO. In the read check `data1` is `0`, so a broken FIFO path would give `0 - 50 = 65486` instead of `250`.
- The push, pop and reset checks inspect the FIFO's internal `fifo_out` and `count` through hierarchical references.

QuestaSim 2025.2 output:

```
=== Arithmetic Tests ===
PASS: ADD 10+5 = 15
PASS: ADD 0+0 = 0
PASS: ADD overflow = 0
PASS: SUB 20-8 = 12
PASS: SUB equal = 0
PASS: SUB underflow = 65535
=== Logic Tests ===
PASS: AND = 3840
PASS: OR = 65535
PASS: XOR diff = 65535
PASS: XOR same = 0
PASS: SHR = 30840
PASS: SHL = 7710
=== FIFO Tests ===
PASS: FIFO push = 300
PASS: FIFO read = 250
PASS: FIFO pop count = 0
=== Edge Case Tests ===
PASS: reset mid-operation count = 0
PASS: AND max = 65535
PASS: OR zero = 0
=== Summary ===
Total: 18  Pass: 18  Fail: 0
```

## Synthesis and timing

![Quartus Flow Summary](docs/images/quartus_flow_summary.png)

The first constraint, a 10 ns clock (100 MHz), failed with -3.335 ns setup slack on a path through the FIFO memory. At 14 ns (`constraints/calculator.sdc`) the design meets timing:

```
Fmax = 1 / (14 ns - 0.665 ns) = 1 / 13.335 ns = 74.99 MHz
```

![Quartus RTL Viewer](docs/images/rtl_viewer.png)

## Known issues

Reviewing the RTL and waveforms, rather than trusting the pass log alone, exposed two issues in the RTL:

1. **The FIFO is written on every ALU operation.** `push_fifo` is tied directly to `alu_done`, and `done` follows `start`, so a result is pushed on every clock edge while `start` is high.
2. **The count is wrong on a simultaneous push and pop.** Both branches assign `count` in the same `always_ff` block, so the pop's `count <= count - 1` wins instead of leaving the count unchanged.

During development, an early FIFO read check returned 65501 instead of 250. That is `15 - 50`, and 15 is the result of the very first test: because of issue 1, the FIFO was handing back the oldest stored result. The final check resets the FIFO first and reads through `selA = 1`.

MUL and NOT are implemented but not covered by the current checks, and no check pushes and pops in the same cycle.

### Planned fixes

- Add a `push` input (`push_fifo = alu_done && push`), expose `fifo_full`/`fifo_empty`, and remove the unused `sel` input.
- Update `count` with one combined case on `{push_ok, pop_ok}`.
- Add checks for MUL, NOT, and a simultaneous push and pop.

## How to run

### Simulation (QuestaSim / ModelSim)

From the repository root:

```bash
vsim -do sim/run.do       # GUI, with waveform
vsim -c -do sim/run.do    # batch, transcript only
```

### Synthesis (Quartus Prime)

1. Create a project with `calculator_main` as the top-level entity and add the three files in `rtl/`.
2. Add `constraints/calculator.sdc` as the timing constraint file.
3. Select the device `5CGXFC7C7F23C8` and run **Processing > Start Compilation**.
4. Check Fmax and slack in **Tools > Timing Analyzer**.

## Repository structure

```
fifo-rtl-calculator/
├── rtl/
│   ├── alu.sv              # ALU (module alu)
│   ├── register.sv         # FIFO (module fifo)
│   └── top.sv              # Top level (module calculator_main)
├── tb/
│   └── tb_calculator.sv    # Self-checking testbench (18 directed checks)
├── sim/
│   └── run.do              # QuestaSim run script
├── constraints/
│   └── calculator.sdc      # 14 ns clock constraint
├── docs/
│   └── images/             # Figures used in this README
├── LICENSE
└── README.md
```

## Tools

- **SystemVerilog** (IEEE 1800): RTL and testbench
- **Questa Altera Starter FPGA Edition 2025.2**: simulation and waveforms
- **Quartus Prime 25.1 Standard Edition**: synthesis, place and route, timing analysis

## Author

**Pranav Jani**, B.Tech Electronics & Communication Engineering, CHARUSAT. Developed as the EC 486 Minor Project.

[GitHub](https://github.com/janipranav38) · [LinkedIn](https://www.linkedin.com/in/janipranav38)

## License

Released under the [MIT License](LICENSE).
