# INT8 Output Systolic Array

### Overview

This project implementsan INT8 output systolic array design for multiplication of two  N x N matrices. The design consists of Processing Elements (PEs) arranged in a two dimension grid ,where each PE performs multiply - accumulate  (MAC) operations. Input matrices are fed into the array through a controller , which manages data movement ,PE enables ,accumulator clearing , and completion signalling. Each PE keeps its partial sum locally , making the architecture output stationary. The design uses 8-bit signed inputs and 32 bit accumulators and supports parameterized matrix dimensions.

### Architecture

The design consists three main blocks :

1. Controller : Generates input  sequences ,control enables, and manages the computation using FSMs.
2. Systolic array : Contains N x N processing elements connected in a two - dimensional arrangement.
3. Processing Element : Performs multiplication and accumulation while storing partial sum locally.

### Block Diagram

![INT8 Output-Stationary Systolic Array](docs/block_diagram.svg)


### Simulation

The design is verified using system verilog test benches.

### Run Simulation

Compile the RTL files and testbench:

```bash
vlib work

vlog -sv rtl/pe_block.sv rtl/array.sv rtl/controller.sv rtl/top_module.sv tb/top_tb.sv
```

Run simulation for different matrix sizes:

**N = 2**
```bash
vsim -c -gN=2 work.top_tb -do "run -all; quit"
```

**N = 3**
```bash
vsim -c -gN=3 work.top_tb -do "run -all; quit"
```

**N = 4**
```bash
vsim -c -gN=4 work.top_tb -do "run -all; quit"
```

### Simulation Results

| Matrix Size | Completion Cycles | Test Status |
|:-----------:|:-----------------:|:-----------:|
| 2 × 2       | 5                 | PASS        |
| 3 × 3       | 8                 | PASS        |
| 4 × 4       | 11                | PASS        |

All test cases passed, verifying the matrix multiplication functionality for different matrix dimensions.

The testbench also verifies consecutive matrix multiplications without resetting the design between operations.

### FPGA Synthesis Results

Target Device: Intel Cyclone V (5CGXFC7C7F23C8)

| Array Size (N × N) | Fmax (MHz) | Logic Utilization (ALMs) | Registers | DSP Blocks | Compilation Status |
|:------------------:|:----------:|:-----------------------:|:---------:|:----------:|:------------------:|
| 2 × 2              | 91.34      | 200                     | 135       | 4          | PASS |
| 3 × 3              | 84.82      | 473                     | 344       | 9          | PASS |
| 4 × 4              | 74.16      | 892                     | 649       | 16         | PASS |
| 5 × 5              | 65.28      | 1,387                   | 1,049     | 25         | PASS |
| 8 × 8              | 68.41      | 3,547                   | 2,826     | 64         | PASS |
| 16 × 16            | —          | —                       | —         | —          | Compilation Failed |


### Project Status

V1: simulation-verified, synthesis done
