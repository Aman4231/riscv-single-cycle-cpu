// Simple 64-word (256-byte) synchronous-write data RAM for LW / SW.
module dmem (
    input  wire        clk,
    input  wire        wr_en,
    input  wire [31:0] addr,
    input  wire [31:0] wd,
    output wire [31:0] rd
);

    reg [31:0] mem [0:63];

    assign rd = mem[addr[7:2]];

    always @(posedge clk) begin
        if (wr_en)
            mem[addr[7:2]] <= wd;
    end

endmodule
