`timescale 1ns/1ps
// Inject one legal instruction per step. This tests execution and writeback;
// the separate Fibonacci test exercises the actual instruction ROM.
module isa_tb;
    bit clk, reset=1, enable=1;
    wire [31:0] pc;
    logic [31:0] injected, regs[0:31], ram[0:63], expected_pc;
    int steps, taken, skipped, seed;
    always #5 clk = ~clk;
    cpu_core dut(.clk(clk),.reset(reset),.step_en(enable),.pc(pc),
                 .instr_out(),.a0_out(),.mem_ok());

    task automatic step(input logic [31:0] ins);
        logic [31:0] a,b,imm,result,next_pc;
        int rd,addr;
        bit write_reg,branch;
        injected=ins;
        a=regs[ins[19:15]];
        b=regs[ins[24:20]];
        rd=ins[11:7];
        imm=$signed(ins[31:20]);
        next_pc=expected_pc+4;
        write_reg=1;
        case (ins[6:0])
            'h37: result={ins[31:12],12'b0};
            'h13,'h33: begin
                if (ins[6:0]=='h13) b=imm;
                case (ins[14:12])
                    0: result=(ins[6:0]=='h33 && ins[30]) ? a-b : a+b;
                    1: result=a<<b[4:0];
                    2: result=$signed(a)<$signed(b);
                    4: result=a^b;
                    5: if(ins[30]) result=$signed(a)>>>b[4:0]; else result=a>>b[4:0];
                    6: result=a|b;
                    7: result=a&b;
                    default: $fatal(1,"Unsupported ALU op");
                endcase
            end
            'h23: begin
                write_reg=0;
                addr=(a+$signed({{20{ins[31]}},ins[31:25],ins[11:7]}))>>2;
                ram[addr]=b;
            end
            'h03: result=ram[(a+imm)>>2];
            'h63: begin
                write_reg=0;
                branch=(a==b)^ins[12];
                if(branch) begin
                    taken++;
                    next_pc=expected_pc+{{19{ins[31]}},ins[31],ins[7],ins[30:25],ins[11:8],1'b0};
                end else skipped++;
            end
            'h6f: begin
                result=expected_pc+4;
                next_pc=expected_pc+{{11{ins[31]}},ins[31],ins[19:12],ins[20],ins[30:21],1'b0};
            end
            default: $fatal(1,"Unsupported instruction %h",ins);
        endcase
        if(write_reg && rd!=0) regs[rd]=result;
        expected_pc=next_pc;
        @(posedge clk); #1;
        if(pc!==expected_pc) $fatal(1,"Step %0d PC %h expected %h",steps,pc,expected_pc);
        for(int k=0;k<32;k++)
            if(dut.u_rf.regs[k]!==regs[k])
                $fatal(1,"Step %0d ins=%h x%0d got=%h want=%h",steps,ins,k,dut.u_rf.regs[k],regs[k]);
        if(ins[6:0]=='h23 && dut.u_dmem.mem[addr]!==ram[addr]) $fatal(1,"Store mismatch");
        steps++;
        @(negedge clk);
    endtask

    initial begin
        expected_pc=0;
        foreach(regs[i]) regs[i]=0;
        if(!$value$plusargs("SEED=%d",seed)) seed=17;
        seed=$urandom(seed);
        repeat(3) @(negedge clk);
        reset=0;
        force dut.instr=injected;
        step(32'h800000b7); // LUI x1,0x80000
        step(32'hfff00113); // ADDI x2,x0,-1
        step(32'h002081b3); // signed boundary wrap
        step(32'h4020d233); // SRA by 31
        step(32'h00202023); step(32'h00002283); // SW/LW
        step(32'h00108463); step(32'h00208463); // BEQ taken / fall-through
        step(32'h00209463); step(32'h00109463); // BNE taken / fall-through
        step(32'h0080036f); // JAL with link
        step(32'h00100013); // attempted x0 write
        for(int i=0;i<256;i++) begin
            logic [4:0] rs1,rs2,rd;
            logic [2:0] fn;
            logic [11:0] imm;
            logic [6:0] ext;
            rs1=$urandom; rs2=$urandom; rd=$urandom; imm=$urandom;
            fn=$urandom_range(7,0);
            if(fn==3) fn=2;
            ext=((fn==0 || fn==5) && $urandom_range(1,0)) ? 7'h20 : 0;
            if(i%2) step({ext,rs2,rs1,fn,rd,7'h33});
            else begin
                if(fn==1 || fn==5) fn=0;
                step({imm,rs1,fn,rd,7'h13});
            end
        end
        release dut.instr;
        if(taken!=2 || skipped!=2) $fatal(1,"Branch outcomes missing");
        $display("DONE: %0d PASSED, 0 FAILED",steps);
        $finish;
    end
endmodule
