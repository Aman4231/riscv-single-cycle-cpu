// DE10-Lite Top-Level: Single-Cycle RV32I RISC-V CPU running Fibonacci live!
//
// Controls:
//   SW[0] = 0 -> Auto-run (~12 instructions/sec, ~1 Fibonacci number/sec!)
//   SW[0] = 1 -> Single-step mode (press KEY[1] to execute 1 instruction at a time)
//   KEY[0]    -> Reset CPU (active-LOW)
//
// Display:
//   HEX5..HEX4 = Current PC (byte offset in hex: 00..2C)
//   HEX3..HEX0 = Register x10 (a0) — Fibonacci sequence: 0,1,1,2,3,5,8,D,15,22,37,59,90,E9,179,262,3DB!
//   LEDR[9]    = CPU step heartbeat
//   LEDR[0]    = mem_ok (ON when LW matches SW in dmem)
module riscv_top (
    input  wire       MAX10_CLK1_50,
    input  wire [1:0] KEY,
    input  wire [9:0] SW,
    output wire [9:0] LEDR,
    output wire [7:0] HEX0,
    output wire [7:0] HEX1,
    output wire [7:0] HEX2,
    output wire [7:0] HEX3,
    output wire [7:0] HEX4,
    output wire [7:0] HEX5
);

    wire clk = MAX10_CLK1_50;

    // 2-FF reset synchronizer
    wire raw_rst = ~KEY[0];
    reg [1:0] rst_pipe = 2'b11;
    always @(posedge clk or posedge raw_rst) begin
        if (raw_rst) rst_pipe <= 2'b11;
        else         rst_pipe <= {rst_pipe[0], 1'b0};
    end
    wire reset = rst_pipe[1];

    // Sync SW[0] (auto vs single-step)
    reg [1:0] mode_sync;
    always @(posedge clk) begin
        if (reset) mode_sync <= 2'b00;
        else       mode_sync <= {mode_sync[0], SW[0]};
    end
    wire single_step = mode_sync[1];

    // Debounce KEY[1] (~10 ms) for single-step mode
    reg [1:0]  btn_sync;
    reg [18:0] deb_cnt;
    reg        btn_clean, btn_prev;
    wire       btn_pulse = btn_clean && !btn_prev;

    always @(posedge clk) begin
        if (reset) begin
            btn_sync  <= 0;
            deb_cnt   <= 0;
            btn_clean <= 0;
            btn_prev  <= 0;
        end else begin
            btn_sync <= {btn_sync[0], ~KEY[1]};
            btn_prev <= btn_clean;
            if (btn_sync[1] == btn_clean)
                deb_cnt <= 0;
            else if (deb_cnt == 19'd499_999) begin
                btn_clean <= btn_sync[1];
                deb_cnt   <= 0;
            end else
                deb_cnt <= deb_cnt + 19'd1;
        end
    end

    // Auto-run tick (~12 instructions/sec -> ~1.3 Fibonacci numbers/sec)
    reg [22:0] tick_cnt = 0;
    reg        auto_tick = 0;
    reg        hb_led = 0;
    always @(posedge clk) begin
        if (reset) begin
            tick_cnt  <= 0;
            auto_tick <= 0;
            hb_led    <= 0;
        end else if (tick_cnt == 23'd4_166_666) begin
            tick_cnt  <= 0;
            auto_tick <= 1'b1;
            hb_led    <= ~hb_led;
        end else begin
            tick_cnt  <= tick_cnt + 23'd1;
            auto_tick <= 1'b0;
        end
    end

    wire step_en = single_step ? btn_pulse : auto_tick;

    wire [31:0] pc, instr, a0;
    wire        mem_ok;

    cpu_core u_cpu (
        .clk       (clk),
        .reset     (reset),
        .step_en   (step_en),
        .pc        (pc),
        .instr_out (instr),
        .a0_out    (a0),
        .mem_ok    (mem_ok)
    );

    assign LEDR = {hb_led, single_step, pc[7:2], 1'b0, mem_ok};

    function [7:0] hex_to_seg;
        input [3:0] n;
        begin
            case (n)
                4'h0: hex_to_seg = 8'b1100_0000;
                4'h1: hex_to_seg = 8'b1111_1001;
                4'h2: hex_to_seg = 8'b1010_0100;
                4'h3: hex_to_seg = 8'b1011_0000;
                4'h4: hex_to_seg = 8'b1001_1001;
                4'h5: hex_to_seg = 8'b1001_0010;
                4'h6: hex_to_seg = 8'b1000_0010;
                4'h7: hex_to_seg = 8'b1111_1000;
                4'h8: hex_to_seg = 8'b1000_0000;
                4'h9: hex_to_seg = 8'b1001_0000;
                4'hA: hex_to_seg = 8'b1000_1000;
                4'hB: hex_to_seg = 8'b1000_0011;
                4'hC: hex_to_seg = 8'b1100_0110;
                4'hD: hex_to_seg = 8'b1010_0001;
                4'hE: hex_to_seg = 8'b1000_0110;
                4'hF: hex_to_seg = 8'b1000_1110;
                default: hex_to_seg = 8'b1111_1111;
            endcase
        end
    endfunction

    assign HEX5 = hex_to_seg(pc[7:4]);
    assign HEX4 = hex_to_seg(pc[3:0]);
    assign HEX3 = hex_to_seg(a0[15:12]);
    assign HEX2 = hex_to_seg(a0[11:8]);
    assign HEX1 = hex_to_seg(a0[7:4]);
    assign HEX0 = hex_to_seg(a0[3:0]);

endmodule
