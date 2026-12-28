# Single-cycle RISC-V CPU for DE10-Lite

A Verilog CPU implementing an RV32I subset with a Fibonacci demo, single-step execution and a SystemVerilog reference model.

[Original bring-up guide (PDF)](docs/riscv_cpu_guide.pdf) | [RTL](rtl/) | [Testbench](tb/riscv_tb.sv) | [DE10-Lite portfolio](https://github.com/Aman4231/DE10_Lite_Portfolio)

## Verification plan

Instruction-level reference model and Fibonacci ROM. **4 runs passed** in the [recorded regression](https://github.com/Aman4231/DE10_Lite_Portfolio/blob/main/RESULTS.md).

## Run the simulation

From the repository root, run the following command with ModelSim on your path.

~~~sh
vsim -c -do run.do
~~~

The [simulation script](run.do) runs the default bench. For the full matrix, see the [Python runner](https://github.com/Aman4231/DE10_Lite_Portfolio/blob/main/regress.py).

## Two independent test paths

- [ROM test](tb/riscv_tb.sv) runs the board program. Its 20 checks include 17 Fibonacci outputs, a loop restart and the zero register.
- [Execution test](tb/isa_tb.sv) injects instructions at the core input, independently decodes them and compares the PC and all 32 registers after each step. It also checks the store against a reference RAM. Each of three seeds runs 12 directed instructions and 256 randomized register or immediate operations.

The execution test bypasses instruction fetch. It exercises a subset of RV32I with aligned word accesses. It does not claim full ISA compliance.

```sh
vlib work
vlog rtl/*.v tb/*.sv
vsim -c work.isa_tb +SEED=17 -do "run -all; quit -f"
```

## Build for the board

Open [the Quartus project](fpga/riscv_cpu.qpf) in Quartus Prime Lite with MAX 10 support installed. Select **Processing > Start Compilation**, then use **Tools > Programmer** to load the generated SOF onto the DE10-Lite.

## Files
```text
riscv-single-cycle-cpu/
├── rtl/
│   ├── reg_file.v     # 32 x 32-bit register file (x0 hardwired to 0)
│   ├── alu.v          # ADD, SUB, AND, OR, XOR, SLT, SLL, SRL, SRA
│   ├── imem.v         # Instruction ROM (RV32I Fibonacci program)
│   ├── dmem.v         # 64-word data RAM (LW / SW)
│   ├── cpu_core.v     # Fetch / Decode / Execute / Memory / Writeback + next-PC
│   └── riscv_top.v    # DE10-Lite wrapper (auto-run or KEY[1] single-step)
├── tb/
│   └── riscv_tb.sv    # Golden Fibonacci checker + x0 invariant + JAL loop check
├── fpga/
│   ├── riscv_cpu.qpf
│   ├── riscv_cpu.qsf
│   └── riscv_cpu.sdc
├── docs/
│   └── riscv_cpu_guide.pdf
└── README.md
```

## DE10-Lite Controls
- **`SW[0] = DOWN`:** **Auto-run** (~12 instructions/s ≈ 1 Fibonacci number/s).
- **`SW[0] = UP`:** **Single-step** (press **`KEY[1]`** to execute 1 instruction per press).
- **`KEY[0]`:** Reset CPU to `PC = 0x00`.
- **`HEX5–HEX4`:** Current `PC` (`00`–`2C`).
- **`HEX3–HEX0`:** Register `x10` (`a0`) Fibonacci sequence (`0000 → 0001 → 0001 → 0002 → 0003 → 0005 → 0008 → 000d → 0015 → 0022 → 0037 → 0059 → 0090 → 00e9 → 0179 → 0262 → 03db`).
- **`LEDR[0]`:** `mem_ok` (`LW` reloaded exact value stored by `SW`).


## Implementation snapshot

Quartus Prime Lite 24.1std reported **3,629 logic elements** and **2,643 registers**. Slow 85 C setup slack was **0.373 ns**. See the [build comparison](https://github.com/Aman4231/DE10_Lite_Portfolio#quartus-implementation) for clock order and device details.

The PDF and HTML guides record earlier bring-up experiments. Use this README and the linked regression for current resource figures and simulation results.
