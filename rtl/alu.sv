module alu #(
    parameter WIDTH = 16
)(
    input  logic              start,
    input  logic [3:0]        operand,
    input  logic [WIDTH-1:0]  A,
    input  logic [WIDTH-1:0]  B,

    output logic [WIDTH-1:0]  result,
    output logic              done
);

always_comb begin
    done = 1'b0;
    result = '0;
    if (start) begin
        done = 1'b1;
        case (operand)
            4'b0000: result = A + B;        // ADD
            4'b0001: result = A - B;        // SUB
            4'b0010: result = A * B;        // MUL
            4'b0011: result = A & B;        // AND
            4'b0100: result = A | B;        // OR
            4'b0101: result = A ^ B;        // XOR
            4'b0110: result = ~A;           // NOT
            4'b0111: result = A >> 1;       // SHIFT RIGHT
            4'b1000: result = A << 1;       // SHIFT LEFT
            default: result = '0;
        endcase
    end
end

endmodule
