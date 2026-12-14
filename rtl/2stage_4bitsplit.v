// 2-stage MAC using the 4-bit split  A*B = ll + 16*(lh + hl) + 256*hh
//   Stage 1: four 4x4 products. ll and hh do not overlap (bits 7:0 and 15:8),
//            so they are stored as one 16-bit word {hh, ll}. lh and hl are
//            added into one 9-bit middle term mid = lh + hl.
//   Stage 2: Y <= Y + {hh,ll} + (mid << 4)   (a 3-operand add, not 5)
// Latency 2, throughput 1 result per clock. 16 + 9 + 1 + 20 = 46 flip-flops.

module mac8 (
    input  wire        clk,
    input  wire        reset,
    input  wire        enable,
    input  wire [7:0]  A,
    input  wire [7:0]  B,
    output reg  [19:0] Y
);

    wire [3:0] a_l = A[3:0], a_h = A[7:4];
    wire [3:0] b_l = B[3:0], b_h = B[7:4];

    wire [7:0] p_ll = a_l * b_l;
    wire [7:0] p_lh = a_l * b_h;
    wire [7:0] p_hl = a_h * b_l;
    wire [7:0] p_hh = a_h * b_h;

    reg [15:0] hhll_r;     // {p_hh, p_ll}
    reg [8:0]  mid_r;      // p_lh + p_hl
    reg        en1;

    always @(posedge clk) begin
        if (reset) begin
            en1 <= 1'b0;
            Y   <= 20'd0;
        end else begin
            hhll_r <= {p_hh, p_ll};
            mid_r  <= {1'b0, p_lh} + {1'b0, p_hl};
            en1    <= enable;
            if (en1)
                Y <= Y + {4'd0, hhll_r} + {7'd0, mid_r, 4'd0};
        end
    end

endmodule
