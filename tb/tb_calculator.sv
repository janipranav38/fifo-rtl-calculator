`timescale 1ns/1ps

// Self-checking directed testbench for calculator_main (18 checks).
//
// Every check compares a value with ===, so X or Z can never count as a pass.
// ALU checks drop start before the next rising clock edge, so they do not
// push into the FIFO. The FIFO checks start from a freshly reset FIFO and
// read the stored result back through MUX A (selA = 1).

module tb_calculator;

    // ---------------- DUT signals ----------------
    logic        clk = 1'b0;
    logic        reset;
    logic        pop;
    logic        selA, selB, sel;
    logic        start;
    logic [3:0]  operand;
    logic [15:0] data1, data2;
    logic [15:0] dataout;

    int pass_cnt = 0;
    int fail_cnt = 0;

    // Opcodes (see rtl/alu.sv)
    localparam logic [3:0] OP_ADD = 4'b0000,
                           OP_SUB = 4'b0001,
                           OP_AND = 4'b0011,
                           OP_OR  = 4'b0100,
                           OP_XOR = 4'b0101,
                           OP_SHR = 4'b0111,
                           OP_SHL = 4'b1000;

    calculator_main #(.WIDTH(16)) dut (
        .clk     (clk),
        .reset   (reset),
        .pop     (pop),
        .selA    (selA),
        .selB    (selB),
        .sel     (sel),
        .start   (start),
        .operand (operand),
        .data1   (data1),
        .data2   (data2),
        .dataout (dataout)
    );

    // 100 MHz clock (10 ns period)
    always #5 clk = ~clk;

    // Waveform dump (VCD) for any simulator's wave viewer
    initial begin
        $dumpfile("dump.vcd");
        $dumpvars(0, tb_calculator);
    end

    // ---------------- Helper tasks ----------------

    // Compares a value and updates the pass/fail counters.
    task automatic check_value(input string name,
                               input logic [15:0] got,
                               input logic [15:0] exp);
        if (got === exp) begin
            pass_cnt++;
            $display("PASS: %s = %0d", name, got);
        end else begin
            fail_cnt++;
            $display("FAIL: %s = %0d (expected %0d)", name, got, exp);
        end
    endtask

    // Applies one ALU operation between clock edges and checks dataout.
    // start falls again before the next rising edge, so nothing is pushed.
    // sel_a = 1 takes operand A from the FIFO instead of data1.
    task automatic run_alu_test(input string       name,
                                input logic [3:0]  op,
                                input logic [15:0] a,
                                input logic [15:0] b,
                                input logic [15:0] exp,
                                input logic        sel_a = 1'b0);
        @(negedge clk);
        operand = op;
        data1   = a;
        data2   = b;
        selA    = sel_a;
        selB    = 1'b0;
        start   = 1'b1;
        #1;                          // let the combinational ALU settle
        check_value(name, dataout, exp);
        start   = 1'b0;
        selA    = 1'b0;
    endtask

    // Computes an ALU result and holds start across one rising edge,
    // so done (= start) pushes the result into the FIFO exactly once.
    task automatic push_alu_result(input logic [3:0]  op,
                                   input logic [15:0] a,
                                   input logic [15:0] b);
        @(negedge clk);
        operand = op;
        data1   = a;
        data2   = b;
        selA    = 1'b0;
        selB    = 1'b0;
        start   = 1'b1;
        @(posedge clk);              // FIFO samples PUSH_FIFO = 1 here
        #1 start = 1'b0;
    endtask

    // Pops one entry on the next rising edge.
    task automatic pop_fifo();
        @(negedge clk);
        pop = 1'b1;
        @(posedge clk);
        #1 pop = 1'b0;
    endtask

    // Clears the FIFO pointers and count.
    task automatic reset_fifo();
        @(negedge clk);
        reset = 1'b1;
        @(negedge clk);
        reset = 1'b0;
    endtask

    // ---------------- Test sequence ----------------
    initial begin
        reset   = 1'b1;
        pop     = 1'b0;
        selA    = 1'b0;
        selB    = 1'b0;
        sel     = 1'b0;
        start   = 1'b0;
        operand = OP_ADD;
        data1   = '0;
        data2   = '0;

        repeat (2) @(posedge clk);
        #1 reset = 1'b0;

        $display("=== Arithmetic Tests ===");
        run_alu_test("ADD 10+5",      OP_ADD, 16'd10,   16'd5,  16'd15);
        run_alu_test("ADD 0+0",       OP_ADD, 16'd0,    16'd0,  16'd0);
        run_alu_test("ADD overflow",  OP_ADD, 16'hFFFF, 16'd1,  16'd0);
        run_alu_test("SUB 20-8",      OP_SUB, 16'd20,   16'd8,  16'd12);
        run_alu_test("SUB equal",     OP_SUB, 16'd15,   16'd15, 16'd0);
        run_alu_test("SUB underflow", OP_SUB, 16'd0,    16'd1,  16'hFFFF);

        $display("=== Logic Tests ===");
        run_alu_test("AND",      OP_AND, 16'hFF00, 16'h0FF0, 16'h0F00);
        run_alu_test("OR",       OP_OR,  16'hFF00, 16'h00FF, 16'hFFFF);
        run_alu_test("XOR diff", OP_XOR, 16'hAAAA, 16'h5555, 16'hFFFF);
        run_alu_test("XOR same", OP_XOR, 16'hABCD, 16'hABCD, 16'h0000);
        run_alu_test("SHR",      OP_SHR, 16'hF0F0, 16'h0000, 16'h7878);
        run_alu_test("SHL",      OP_SHL, 16'h0F0F, 16'h0000, 16'h1E1E);

        $display("=== FIFO Tests ===");
        reset_fifo();                                   // start from an empty FIFO

        // Push: 100 + 200 = 300 is written into the FIFO once.
        push_alu_result(OP_ADD, 16'd100, 16'd200);
        check_value("FIFO push", dut.fifo_out, 16'd300);

        // Read: A comes from the FIFO (selA = 1). data1 is 0, so if the
        // FIFO path were broken the result would be 0 - 50 = 65486, not 250.
        run_alu_test("FIFO read", OP_SUB, 16'd0, 16'd50, 16'd250, 1'b1);

        // Pop: the only entry is removed, so the FIFO is empty again.
        pop_fifo();
        check_value("FIFO pop count", dut.fifo_inst.count, 16'd0);

        $display("=== Edge Case Tests ===");
        // Reset in the middle of an operation clears the FIFO.
        push_alu_result(OP_ADD, 16'd1, 16'd2);          // count = 1
        push_alu_result(OP_ADD, 16'd3, 16'd4);          // count = 2
        @(negedge clk);
        operand = OP_ADD;
        data1   = 16'd5;
        data2   = 16'd6;
        start   = 1'b1;                                 // operation in progress
        #1 reset = 1'b1;                                // asynchronous reset
        @(posedge clk);                                 // no push while reset is high
        #1;
        start   = 1'b0;
        reset   = 1'b0;
        check_value("reset mid-operation count", dut.fifo_inst.count, 16'd0);

        run_alu_test("AND max", OP_AND, 16'hFFFF, 16'hFFFF, 16'hFFFF);
        run_alu_test("OR zero", OP_OR,  16'h0000, 16'h0000, 16'h0000);

        $display("=== Summary ===");
        $display("Total: %0d  Pass: %0d  Fail: %0d", pass_cnt + fail_cnt, pass_cnt, fail_cnt);
        $stop;
    end

endmodule
