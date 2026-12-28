// 32 x 32-bit RISC-V register file.
// Register x0 is permanently hardwired to 0.
module reg_file (
    input  wire        clk,
    input  wire        reset,
    input  wire        wr_en,
    input  wire [4:0]  rs1,
    input  wire [4:0]  rs2,
    input  wire [4:0]  rd,
    input  wire [31:0] wd,
    output wire [31:0] rd1,
    output wire [31:0] rd2,
    output wire [31:0] x10_out,  // a0 exported for DE10-Lite display
    output wire [31:0] x6_out    // t1 exported for LW/SW self-check
);

    reg [31:0] regs [0:31];
    integer i;

    assign rd1     = (rs1 == 5'd0) ? 32'd0 : regs[rs1];
    assign rd2     = (rs2 == 5'd0) ? 32'd0 : regs[rs2];
    assign x10_out = regs[10];
    assign x6_out  = regs[6];

    always @(posedge clk) begin
        if (reset) begin
            for (i = 0; i < 32; i = i + 1)
                regs[i] <= 32'd0;
        end else if (wr_en && rd != 5'd0) begin
            regs[rd] <= wd;
        end
    end

endmodule
