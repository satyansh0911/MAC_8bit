// 2-stage MAC, 4-bit split, with the enable applied in stage 1 instead of at Y.
//   Stage 1: four 4x4 products; ll and hh stored as one 16-bit word {hh,ll};
//            lh + hl stored as one 9-bit term mid. When enable = 0 (or reset = 1)
//            both words are loaded with 0, so they add nothing.
//   Stage 2: Y <= Y + {hh,ll} + (mid << 4)   (no enable on the Y register)
// Compared with mac8_pp3: no en1 flip-flop and no enable mux on the 20 Y flip-flops,
// at the cost of 25 AND gates in stage 1. Latency 2, throughput 1 per clock, 45 flops.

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

    wire       go    = enable & ~reset;
    wire [15:0] hhll = {p_hh, p_ll};
    wire [8:0]  mid  = {1'b0, p_lh} + {1'b0, p_hl};

    reg [15:0] hhll_r;
    reg [8:0]  mid_r;

    always @(posedge clk) begin
        hhll_r <= go ? hhll : 16'd0;
        mid_r  <= go ? mid  : 9'd0;
        if (reset)
            Y <= 20'd0;
        else
            Y <= Y + {4'd0, hhll_r} + {7'd0, mid_r, 4'd0};
    end

endmodule
