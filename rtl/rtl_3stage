// 3-stage pipelined unsigned 8-bit MAC (same ports as the baseline)
//   Stage 1: register A, B, enable
//   Stage 2: multiply, register 16-bit product (+ delayed enable)
//   Stage 3: accumulate  Y <= Y + product  (when delayed enable = 1)
// Latency: 3 clock cycles from input to Y. Throughput: 1 MAC per cycle.
// reset (synchronous, active high) clears Y and flushes the in-flight data.

module mac8 (
    input  wire        clk,
    input  wire        reset,
    input  wire        enable,
    input  wire [7:0]  A,
    input  wire [7:0]  B,
    output reg  [19:0] Y
);

    // Stage 1 registers
    reg [7:0]  a_r, b_r;
    reg        en1;
    // Stage 2 registers
    reg [15:0] p_r;
    reg        en2;

    always @(posedge clk) begin
        if (reset) begin
            en1 <= 1'b0;
            en2 <= 1'b0;
            Y   <= 20'd0;
        end else begin
            a_r <= A;
            b_r <= B;
            en1 <= enable;

            p_r <= a_r * b_r;
            en2 <= en1;

            if (en2)
                Y <= Y + p_r;
        end
    end

endmodule
