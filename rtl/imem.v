// Instruction ROM containing a real RV32I Fibonacci program.
// Computes 0, 1, 1, 2, 3, 5, 8, 13, 21, 34, 55, 89, 144, 233, 377, 610, 987
// outputting each number to register x10 (a0), storing/reloading dmem[0],
// and looping cleanly forever.
module imem (
    input  wire [31:0] addr,
    output reg  [31:0] instr
);

    always @(*) begin
        case (addr[7:2])
            6'd0:  instr = 32'h00000093; // 0x00: ADDI x1,  x0, 0
            6'd1:  instr = 32'h00100113; // 0x04: ADDI x2,  x0, 1
            6'd2:  instr = 32'h3DB00213; // 0x08: ADDI x4,  x0, 987
            6'd3:  instr = 32'h00008533; // 0x0C: ADD  x10, x1, x0   (output a0!)
            6'd4:  instr = 32'h00A02023; // 0x10: SW   x10, 0(x0)    (store a0)
            6'd5:  instr = 32'h00002303; // 0x14: LW   x6,  0(x0)    (read back)
            6'd6:  instr = 32'h002081B3; // 0x18: ADD  x3,  x1, x2   (next = prev+curr)
            6'd7:  instr = 32'h000100B3; // 0x1C: ADD  x1,  x2, x0   (prev = curr)
            6'd8:  instr = 32'h00018133; // 0x20: ADD  x2,  x3, x0   (curr = next)
            6'd9:  instr = 32'h001223B3; // 0x24: SLT  x7,  x4, x1   (987 < prev?)
            6'd10: instr = 32'hFE0382E3; // 0x28: BEQ  x7,  x0, -28  (loop to 0x0C)
            6'd11: instr = 32'hFD5FF06F; // 0x2C: JAL  x0,  -44      (restart at 0x00)
            default: instr = 32'h00000013; // NOP (ADDI x0, x0, 0)
        endcase
    end

endmodule
