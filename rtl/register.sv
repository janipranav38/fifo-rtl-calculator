module fifo (
    input  logic         CLK,
    input  logic         RESET,
    input  logic         PUSH_FIFO,
    input  logic         POP_FIFO,
    input  logic [15:0]  FIFO_IN,

    output logic         FIFO_FULL,
    output logic         FIFO_EMPTY,
    output logic [15:0]  FIFO_OUT
);

    // 8-deep FIFO
    logic [15:0] mem [0:7];
    logic [2:0]  head, tail;
    logic [3:0]  count;

    assign FIFO_FULL  = (count == 8);
    assign FIFO_EMPTY = (count == 0);
    assign FIFO_OUT   = mem[head];

    always_ff @(posedge CLK or posedge RESET) begin
        if (RESET) begin
            head  <= 0;
            tail  <= 0;
            count <= 0;
        end else begin
            // PUSH
            if (PUSH_FIFO && !FIFO_FULL) begin
                mem[tail] <= FIFO_IN;
                tail      <= tail + 1;
                count     <= count + 1;
            end
            // POP
            if (POP_FIFO && !FIFO_EMPTY) begin
                head  <= head + 1;
                count <= count - 1;
            end
        end
    end

endmodule
