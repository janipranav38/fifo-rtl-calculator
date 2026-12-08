module calculator_main #(
    parameter WIDTH = 16
)(
    input  logic              clk,
    input  logic              reset,
    input  logic              pop,
    input  logic              selA,      // select between data1 / fifo_out
    input  logic              selB,      // select between data2 / fifo_out
    input  logic              sel,       // currently unused in this version
    input  logic              start,     // ALU start
    input  logic [3:0]        operand,   // operation select
    input  logic [WIDTH-1:0]  data1,
    input  logic [WIDTH-1:0]  data2,
    output logic [WIDTH-1:0]  dataout
);

    logic [WIDTH-1:0] fifo_out;
    logic             fifo_full, fifo_empty;
    logic [WIDTH-1:0] alu_result;
    logic             alu_done;
    logic [WIDTH-1:0] A, B;
    logic             push_fifo;

    assign A = selA ? fifo_out : data1;
    assign B = selB ? fifo_out : data2;

    assign push_fifo = alu_done;

    alu #(.WIDTH(WIDTH)) alu_inst (
        .start   (start),
        .operand (operand),
        .A       (A),
        .B       (B),
        .result  (alu_result),
        .done    (alu_done)
    );

    fifo fifo_inst (
        .CLK        (clk),
        .RESET      (reset),
        .PUSH_FIFO  (push_fifo),
        .POP_FIFO   (pop),
        .FIFO_IN    (alu_result),
        .FIFO_FULL  (fifo_full),
        .FIFO_EMPTY (fifo_empty),
        .FIFO_OUT   (fifo_out)
    );

    assign dataout = alu_result;

endmodule
