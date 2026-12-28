// Clean single-cycle 32-bit RV32I RISC-V processor core.
// Supports: ADD, SUB, AND, OR, XOR, SLT, SLL, SRL, SRA,
//           ADDI, ANDI, ORI, XORI, LW, SW, BEQ, BNE, JAL, LUI.
module cpu_core (
    input  wire        clk,
    input  wire        reset,
    input  wire        step_en,     // 1 = advance PC/state by 1 instruction
    output reg  [31:0] pc,
    output wire [31:0] instr_out,
    output wire [31:0] a0_out,      // register x10 value (for display/verification)
    output wire        mem_ok       // verifies LW x6 == SW x10
);

    // Fetch
    wire [31:0] instr;
    assign instr_out = instr;
    imem u_imem (.addr(pc), .instr(instr));

    // Decode fields
    wire [6:0] opcode = instr[6:0];
    wire [4:0] rd     = instr[11:7];
    wire [2:0] funct3 = instr[14:12];
    wire [4:0] rs1    = instr[19:15];
    wire [4:0] rs2    = instr[24:20];
    wire [6:0] funct7 = instr[31:25];

    // Sign-extended immediates
    wire [31:0] imm_i = {{20{instr[31]}}, instr[31:20]};
    wire [31:0] imm_s = {{20{instr[31]}}, instr[31:25], instr[11:7]};
    wire [31:0] imm_b = {{19{instr[31]}}, instr[31], instr[7], instr[30:25], instr[11:8], 1'b0};
    wire [31:0] imm_u = {instr[31:12], 12'd0};
    wire [31:0] imm_j = {{11{instr[31]}}, instr[31], instr[19:12], instr[20], instr[30:21], 1'b0};

    // Opcodes
    localparam OP_RTYPE  = 7'b0110011;
    localparam OP_ITYPE  = 7'b0010011;
    localparam OP_LOAD   = 7'b0000011;
    localparam OP_STORE  = 7'b0100011;
    localparam OP_BRANCH = 7'b1100011;
    localparam OP_JAL    = 7'b1101111;
    localparam OP_LUI    = 7'b0110111;

    // Control signals
    reg        reg_wr, mem_wr, alu_src_imm;
    reg [3:0]  alu_op;
    reg [1:0]  wb_sel; // 0=ALU, 1=DMEM, 2=PC+4, 3=IMM_U

    always @(*) begin
        reg_wr      = 1'b0;
        mem_wr      = 1'b0;
        alu_src_imm = 1'b0;
        alu_op      = 4'd0; // ADD
        wb_sel      = 2'd0;

        case (opcode)
            OP_RTYPE: begin
                reg_wr = 1'b1;
                case (funct3)
                    3'b000: alu_op = funct7[5] ? 4'd1 : 4'd0; // SUB / ADD
                    3'b111: alu_op = 4'd2;                    // AND
                    3'b110: alu_op = 4'd3;                    // OR
                    3'b100: alu_op = 4'd4;                    // XOR
                    3'b010: alu_op = 4'd5;                    // SLT
                    3'b001: alu_op = 4'd6;                    // SLL
                    3'b101: alu_op = funct7[5] ? 4'd8 : 4'd7; // SRA / SRL
                    default: alu_op = 4'd0;
                endcase
            end
            OP_ITYPE: begin
                reg_wr      = 1'b1;
                alu_src_imm = 1'b1;
                case (funct3)
                    3'b000: alu_op = 4'd0; // ADDI
                    3'b111: alu_op = 4'd2; // ANDI
                    3'b110: alu_op = 4'd3; // ORI
                    3'b100: alu_op = 4'd4; // XORI
                    3'b010: alu_op = 4'd5; // SLTI
                    default: alu_op = 4'd0;
                endcase
            end
            OP_LOAD: begin
                reg_wr      = 1'b1;
                alu_src_imm = 1'b1;
                wb_sel      = 2'd1;
            end
            OP_STORE: begin
                mem_wr      = 1'b1;
                alu_src_imm = 1'b1;
            end
            OP_BRANCH: begin
                alu_op = 4'd1; // SUB to compare
            end
            OP_JAL: begin
                reg_wr = 1'b1;
                wb_sel = 2'd2; // link address PC+4
            end
            OP_LUI: begin
                reg_wr = 1'b1;
                wb_sel = 2'd3;
            end
            default: ;
        endcase
    end

    // Register file
    wire [31:0] rs1_val, rs2_val, wb_data, x6_val;
    reg_file u_rf (
        .clk     (clk),
        .reset   (reset),
        .wr_en   (step_en && reg_wr),
        .rs1     (rs1),
        .rs2     (rs2),
        .rd      (rd),
        .wd      (wb_data),
        .rd1     (rs1_val),
        .rd2     (rs2_val),
        .x10_out (a0_out),
        .x6_out  (x6_val)
    );

    // ALU
    wire [31:0] imm_alu = (opcode == OP_STORE) ? imm_s : imm_i;
    wire [31:0] alu_b   = alu_src_imm ? imm_alu : rs2_val;
    wire [31:0] alu_res;
    wire        alu_zero;

    alu u_alu (
        .a      (rs1_val),
        .b      (alu_b),
        .op     (alu_op),
        .result (alu_res),
        .zero   (alu_zero)
    );

    // Data memory
    wire [31:0] mem_rd;
    dmem u_dmem (
        .clk   (clk),
        .wr_en (step_en && mem_wr),
        .addr  (alu_res),
        .wd    (rs2_val),
        .rd    (mem_rd)
    );

    // Writeback mux
    wire [31:0] pc_plus4 = pc + 32'd4;
    assign wb_data = (wb_sel == 2'd1) ? mem_rd   :
                     (wb_sel == 2'd2) ? pc_plus4 :
                     (wb_sel == 2'd3) ? imm_u    : alu_res;

    // Next PC logic
    wire take_beq = (opcode == OP_BRANCH) && (funct3 == 3'b000) &&  alu_zero;
    wire take_bne = (opcode == OP_BRANCH) && (funct3 == 3'b001) && !alu_zero;
    wire take_jal = (opcode == OP_JAL);

    wire [31:0] next_pc = take_jal              ? (pc + imm_j) :
                          (take_beq | take_bne) ? (pc + imm_b) : pc_plus4;

    always @(posedge clk) begin
        if (reset)
            pc <= 32'd0;
        else if (step_en)
            pc <= next_pc;
    end

    // Self-check flag: high whenever LW just reloaded the same value as a0
    assign mem_ok = (x6_val == a0_out);

endmodule
