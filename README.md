# INT8 Output-Stationary Systolic Array Matrix Multiplier

A parameterized INT8 matrix-multiplication accelerator written in SystemVerilog. It computes `C = A x B` for two N x N signed 8-bit matrices using an output-stationary systolic array of multiply-accumulate (MAC) processing elements.

The project was built in three versions, each fixing a limitation of the previous one:

| Version | Tag  | Interface                                  | Array size | Largest case that compiles (Cyclone V) |
|:-------:|:----:|--------------------------------------------|:----------:|:--------------------------------------:|
| v1      | `v1` | A, B and C as wide flattened ports         | N x N      | 8 x 8                                  |
| v2      | `v2` | Memory-load interface (write port + read port) | N x N  | 8 x 8                                  |
| v3      | `v3` | Same interface as v2, plus **tiling**      | T x T (fixed) | 16 x 16 (tested)                    |

In v3 the physical array has a fixed size `T x T`, and larger `N x N` matrices are split into `T x T` tiles that are processed one after another. This removes the DSP-block limit that stopped v1 and v2 from compiling at 16 x 16.

---

## Architecture

```mermaid
flowchart LR
    W["Write port<br/>wr_en, wr_sel, wr_addr, data"] --> AM["A memory (N x N)"]
    W --> BM["B memory (N x N)"]
    S["start / done"] --> C["Controller FSM<br/>tile counters bi, bj, bk"]
    C -->|"addresses"| AM
    C -->|"addresses"| BM
    AM -->|"T values per cycle"| ARR["T x T systolic array<br/>output-stationary PEs"]
    BM -->|"T values per cycle"| ARR
    C -->|"enables, clr"| ARR
    ARR -->|"accumulators"| CM["C memory (N x N)"]
    C -->|"read, bi, bj"| CM
    CM --> R["Read port<br/>rd_addr, rd_data"]
```

The original array block diagram (PEs, input skew and controller):

![INT8 Output-Stationary Systolic Array](docs/block_diagram.svg)

### Blocks

1. **Processing element (`pe_block`)**: multiplies two signed 8-bit inputs and adds the product to a local 32-bit accumulator (`acc += a * b`). Inputs are passed on to the right and downward neighbours through registers, one PE per clock. `en` gates only the accumulation (the pass-through never stops), and `clr` clears the accumulator.
2. **Systolic array (`array`)**: a `T x T` grid of PEs. Matrix A enters from the left edge, matrix B from the top edge. The accumulators stay in place, so the design is output-stationary and PE(i, j) holds `C[i][j]` at the end of a pass.
3. **Controller (`controller`)**: an FSM that generates the skewed input schedule, the per-PE enables, the accumulator clear, the tile counters and the `busy` / `done` handshake.
4. **Wrapper (`wrapper`)**: holds the A, B and C memories, accepts writes while the design is idle, and copies each finished tile of accumulators into the C memory.
5. **Top module (`top_module`)**: connects the blocks and exposes a small fixed interface.

### Dataflow and timing

For one `T x T` pass:

- Row `r` of A is delayed by `r` cycles and column `c` of B by `c` cycles (the skew), so the matching elements meet in the right PE.
- PE(r, c) is enabled in cycles `r + c` to `r + c + T - 1`, one cycle per term of its dot product.
- Zeros are fed on the edges outside the valid window, so an idle PE never changes its accumulator.
- A pass takes `3T - 2` cycles.

### Tiling (v3)

An `N x N` multiplication is split into `(N/T) x (N/T)` tiles:

```
C_tile(bi, bj) = sum over bk of  A_tile(bi, bk) x B_tile(bk, bj)
```

For each output tile the array runs `N/T` passes **without clearing the accumulators between passes**, so the partial products add up in place. After the last pass the `T x T` accumulators are copied into the C memory at position `(bi*T, bj*T)`, then cleared for the next output tile.

Total cycles:

```
cycles = (N/T)^3 * (3T - 2) + 2 * (N/T)^2
```

Choosing a smaller `T` uses fewer DSP blocks but takes more cycles (see the results below).

---

## Interface (v2 and v3)

### Parameters

| Parameter | Meaning                         | Default |
|-----------|---------------------------------|:-------:|
| `N`       | Matrix size (N x N)             | 16      |
| `T`       | Physical array size (T x T)     | 8       |
| `W`       | Input width in bits (signed)    | 8       |
| `ACC_W`   | Accumulator width in bits       | 32      |

`N` must be a multiple of `T`, with `N / T >= 2`.

### Ports

| Port      | Dir | Width            | Description                                              |
|-----------|:---:|------------------|----------------------------------------------------------|
| `clk`     | in  | 1                | Clock                                                    |
| `rst`     | in  | 1                | Synchronous reset                                        |
| `wr_en`   | in  | 1                | Write enable (ignored while `busy`)                      |
| `wr_sel`  | in  | 1                | 0 = write matrix A, 1 = write matrix B                   |
| `wr_addr` | in  | `log2(N*N)`      | Element address, row-major                               |
| `data`    | in  | `W`              | Signed element value                                     |
| `start`   | in  | 1                | One-clock pulse starts a multiplication                  |
| `done`    | out | 1                | High when the result is ready (stays high until `start`) |
| `rd_addr` | in  | `log2(N*N)`      | Result element address, row-major                        |
| `rd_data` | out | `ACC_W`          | Signed result element, `C[rd_addr]` (combinational read) |

### Usage

1. Write all `N*N` elements of A (`wr_sel = 0`) and of B (`wr_sel = 1`), one per clock, in row-major order.
2. Pulse `start` for one clock.
3. Wait until `done` is high. Writes during the run are ignored.
4. Read the result by setting `rd_addr` to each element address (row-major).

The next multiplication can start right away; no reset is needed in between.

---

## Repository layout

```
rtl/    pe_block.sv  array.sv  controller.sv  wrapper.sv  top_module.sv
tb/     tb_top.sv
quartus/  Quartus project, timing constraints
docs/   block diagram
```

---

## Simulation

### Testbench

`tb/tb_top.sv` is self-checking: every test compares the **whole** result matrix with a golden `A x B` computed inside the testbench and prints PASS or FAIL.

| Test | What it checks |
|------|----------------|
| Identity | `I x B` must equal `B` |
| Extreme values | `-128 x -128` and `-128 x 127` (signed range, accumulator width) |
| Random runs | Five back-to-back random multiplications with **no reset** in between |
| Write protection | Random garbage writes into A and B on every cycle of a run must be ignored |
| Handshake | `busy` high and `done` low right after `start`; result is read in the cycle `done` first rises |

The testbench was also checked against deliberately broken versions of the design (reversed index order, late `busy`, missing accumulator clear between tiles, tile copied to the wrong position), and it fails each of them.

### Run

```bash
vlib work
vlog -sv rtl/pe_block.sv rtl/array.sv rtl/controller.sv rtl/wrapper.sv rtl/top_module.sv tb/tb_top.sv
vsim -c -gN=16 -gT=4 work.tb_top -do "run -all; quit"
vsim -c -gN=16 -gT=8 work.tb_top -do "run -all; quit"
```

Any other SystemVerilog simulator works the same way. With Verilator:

```bash
verilator --binary --timing -GN=16 -GT=4 --top-module tb_top -Mdir obj \
    tb/tb_top.sv rtl/pe_block.sv rtl/array.sv rtl/controller.sv rtl/wrapper.sv rtl/top_module.sv
./obj/Vtb_top
```

### Simulation results

v3 (tiled):

| Matrix (N) | Array (T) | Passes (N/T)^3 | Cycles | Test status |
|:----------:|:---------:|:--------------:|:------:|:-----------:|
| 16 x 16    | 4 x 4     | 64             | 672    | PASS        |
| 16 x 16    | 8 x 8     | 8              | 184    | PASS        |

Cycle counts follow the formula `(N/T)^3 * (3T - 2) + 2 * (N/T)^2`.

v1 (no tiling, array size = matrix size):

| Matrix Size | Completion Cycles | Test Status |
|:-----------:|:-----------------:|:-----------:|
| 2 x 2       | 5                 | PASS        |
| 3 x 3       | 8                 | PASS        |
| 4 x 4       | 11                | PASS        |

---

## FPGA synthesis results

Target device: Intel Cyclone V `5CGXFC7C7F23C8` (156 DSP blocks, 56,480 ALMs), Quartus Prime Lite 20.1.1. Fmax is the value reported by the Timing Analyzer.

### v1: flattened-port interface

| Array Size (N x N) | Fmax (MHz) | ALMs  | Registers | DSP Blocks | Status |
|:------------------:|:----------:|:-----:|:---------:|:----------:|:------:|
| 2 x 2              | 91.34      | 200   | 135       | 4          | PASS   |
| 3 x 3              | 84.82      | 473   | 344       | 9          | PASS   |
| 4 x 4              | 74.16      | 892   | 649       | 16         | PASS   |
| 5 x 5              | 65.28      | 1,387 | 1,049     | 25         | PASS   |
| 8 x 8              | 68.41      | 3,547 | 2,826     | 64         | PASS   |
| 16 x 16            | -          | -     | -         | -          | Compilation failed |

### v2: memory-load interface

| Array Size (N x N) | Fmax (MHz) | ALMs  | Registers | DSP Blocks | Status |
|:------------------:|:----------:|:-----:|:---------:|:----------:|:------:|
| 2 x 2              | 93.40      | 144   | 200       | 4          | PASS   |
| 3 x 3              | 76.90      | 395   | 489       | 9          | PASS   |
| 4 x 4              | 78.80      | 663   | 906       | 16         | PASS   |
| 5 x 5              | 65.06      | 1,303 | 1,450     | 25         | PASS   |
| 8 x 8              | 61.51      | 2,666 | 3,851     | 64         | PASS   |
| 16 x 16            | -          | -     | -         | -          | Compilation failed: needs 256 DSP blocks, the device has 156 |

### v3: tiled (16 x 16 matrices)

| Matrix (N) | Array (T) | Cycles | Latency at Fmax (us) | Fmax (MHz) | ALMs  | Registers | DSP Blocks | Status |
|:----------:|:---------:|:------:|:--------------------:|:----------:|:-----:|:---------:|:----------:|:------:|
| 16 x 16    | 4 x 4     | 672    | 13.2                 | 50.94      | 7,081 | 12,946    | 16         | PASS   |
| 16 x 16    | 8 x 8     | 184    | 3.6                  | 51.66      | 9,024 | 15,120    | 64         | PASS   |

Latency is computed as `cycles / Fmax`. The v3 design uses 62 I/O pins (independent of N and T) and no block RAM.

### Observations

- **Tiling fixes the size limit.** v1 and v2 need one DSP block per matrix element pair (N^2 of them), so 16 x 16 needs 256 blocks and does not fit. v3 needs only T^2 blocks, so the same 16 x 16 problem fits with 16 or 64.
- **Area versus speed trade-off.** Going from T = 4 to T = 8 uses 4x the DSP blocks and about 1.3x the ALMs, and cuts the latency by about 3.7x (13.2 us to 3.6 us).
- **Fixed interface.** The memory-load interface keeps the pin count constant. A flattened-port design needs thousands of pins at 16 x 16.
- **Fmax.** The tiled design runs at about 51 MHz, lower than the v2 8 x 8 design (61.5 MHz). The A, B and C memories are built from registers (0 block-memory bits used), so the wide read multiplexers are the most likely cause; this has not yet been confirmed with a critical-path report.
- **Registers.** Most of the register count in v3 comes from the three memories (A and B at 8 bits per element, C at 32 bits per element) rather than from the PEs.

---

## Limitations and future work

- `N` must be a multiple of `T` with `N / T >= 2`.
- The memories are register arrays; mapping them to block RAM (for example with one bank per row of A and per column of B) would reduce ALM use and improve Fmax.
- The array sits partly idle while one pass drains and the next fills; overlapping consecutive passes would improve utilization.
- Run an RTL-to-GDS flow (OpenLane) to get area, power and timing numbers for an ASIC target.
- Add a weight-stationary dataflow option and compare.

---

## Project status

- v1: simulation-verified, synthesized
- v2: simulation-verified, synthesized
- v3: simulation-verified, synthesized (16 x 16 matrices on 4 x 4 and 8 x 8 arrays)
