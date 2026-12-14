// 4-stage pipelined unsigned 8-bit MAC (same ports as the baseline)
//   Stage 1: register A, B, enable
//   Stage 2: two 8x4 partial products (A*B[3:0], A*B[7:4]), registered
//   Stage 3: add partial products (second shifted by 4), registered 16-bit product
//   Stage 4: accumulate  Y <= Y + product  (when the delayed enable is 1)
// Latency: 4 clock cycles from input to Y. Throughput: 1 MAC per cycle.
// reset (synchronous, active high) clears Y and flushes the in-flight data.

module mac8 (
    input  wire        clk,
    input  wire        reset,
    input  wire        enable,
    input  wire [7:0]  A,
    input  wire [7:0]  B,
    output reg  [19:0] Y
);

    // Stage 1
    reg [7:0]  a_r, b_r;
    reg        en1;
    // Stage 2
    reg [11:0] pp0_r, pp1_r;
    reg        en2;
    // Stage 3
    reg [15:0] p_r;
    reg        en3;

    always @(posedge clk) begin
        if (reset) begin
            en1 <= 1'b0;
            en2 <= 1'b0;
            en3 <= 1'b0;
            Y   <= 20'd0;
        end else begin
            // stage 1
            a_r <= A;
            b_r <= B;
            en1 <= enable;

            // stage 2
            pp0_r <= a_r * b_r[3:0];
            pp1_r <= a_r * b_r[7:4];
            en2   <= en1;

            // stage 3
            p_r <= {4'b0, pp0_r} + {pp1_r, 4'b0};
            en3 <= en2;

            // stage 4
            if (en3)
                Y <= Y + p_r;
        end
    end

endmodule
