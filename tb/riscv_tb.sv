`timescale 1ns/1ps

// Self-checking RV32I RISC-V testbench with golden Fibonacci reference model.
// Checks:
//   1. Exact Fibonacci sequence 0, 1, 1, 2, 3, 5, 8, 13, 21, 34, 55, 89, 144, 233, 377, 610, 987
//   2. SW / LW roundtrip through dmem[0] (x6 == x10)
//   3. Loop restart via JAL (wraps back to PC = 0x00 and outputs 0 again)
//   4. Register x0 stays strictly 0
module riscv_tb;
    logic        clk = 0;
    logic        reset = 1;
    logic        step_en = 1;
    logic [31:0] pc, instr, a0;
    logic        mem_ok;

    always #10 clk = ~clk;

    cpu_core dut (
        .clk       (clk),
        .reset     (reset),
        .step_en   (step_en),
        .pc        (pc),
        .instr_out (instr),
        .a0_out    (a0),
        .mem_ok    (mem_ok)
    );

    int golden[17] = '{0, 1, 1, 2, 3, 5, 8, 13, 21, 34, 55, 89, 144, 233, 377, 610, 987};
    int idx = 0;
    int passed = 0, failed = 0;
    bit wrapped = 0;

    task automatic check(input string msg, input logic cond);
        if (cond) begin $display("[PASS] %s", msg); passed++; end
        else      begin $display("[FAIL] %s (t=%0t)", msg, $time); failed++; end
    endtask

    initial begin
        $display("=== RV32I RISC-V CPU Testbench Started ===");
        repeat (3) @(posedge clk);
        @(negedge clk); reset = 0;

        for (int cyc = 0; cyc < 220; cyc++) begin
            @(posedge clk); #1;

            // x0 must always remain 0
            if (dut.u_rf.regs[0] !== 32'd0) begin
                $display("[FAIL] x0 corrupted to %0d", dut.u_rf.regs[0]);
                failed++;
            end

            // After LW instruction (PC just left 0x14 -> 0x18), check a0 and LW==SW
            if (pc == 32'h18 && idx < 17) begin
                check($sformatf("Fib[%0d] a0=%0d (0x%03h), LW==SW", idx, golden[idx], golden[idx]),
                      (a0 == golden[idx]) && mem_ok);
                idx++;
            end

            // Verify JAL restarts cleanly at PC = 0x00 after 987
            if (idx == 17 && pc == 32'h00) begin
                wrapped = 1;
                break;
            end
        end

        check("All 17 Fibonacci numbers verified", idx == 17);
        check("JAL looped CPU cleanly back to PC=0x00", wrapped == 1'b1);
        check("Register x0 hardwired to 0", dut.u_rf.regs[0] === 32'd0);

        $display("===================================");
        $display("DONE: %0d PASSED, %0d FAILED", passed, failed);
        $display("===================================");
        if (failed != 0) $fatal(1, "RISC-V testbench failed!");
        $finish;
    end
endmodule
