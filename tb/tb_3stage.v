`timescale 1ns/1ps

module tb_mac8_pipe;

    reg         clk = 0;
    reg         reset, enable;
    reg  [7:0]  A, B;
    wire [19:0] Y;

    mac8 dut (.clk(clk), .reset(reset), .enable(enable), .A(A), .B(B), .Y(Y));

    always #5 clk = ~clk;

    // Cycle-accurate reference model of the 3-stage pipeline
    reg  [7:0]  m_a, m_b;
    reg         m_en1, m_en2;
    reg  [15:0] m_p;
    reg  [19:0] m_Y;

    // Ideal (unpipelined) accumulator, used for the end-to-end check
    reg  [19:0] ideal;

    integer errors = 0;
    integer i;

    task step(input r, input en, input [7:0] a, input [7:0] b);
        begin
            reset = r; enable = en; A = a; B = b;

            // update reference model (last stage first)
            if (r) begin
                m_en1 = 0; m_en2 = 0; m_Y = 0;
            end else begin
                if (m_en2) m_Y = m_Y + m_p;
                m_p   = m_a * m_b;
                m_en2 = m_en1;
                m_a   = a;
                m_b   = b;
                m_en1 = en;
            end

            @(posedge clk); #1;
            if (Y !== m_Y) begin
                errors = errors + 1;
                $display("FAIL: rst=%b en=%b A=%0d B=%0d  Y=%0d expected=%0d",
                         r, en, a, b, Y, m_Y);
            end
        end
    endtask

    // Idle for 2 cycles so everything in flight reaches Y
    task drain;
        begin
            step(0, 0, 0, 0);
            step(0, 0, 0, 0);
        end
    endtask

    task check_ideal;
        begin
            if (Y !== ideal) begin
                errors = errors + 1;
                $display("FAIL (end-to-end): Y=%0d ideal=%0d", Y, ideal);
            end
        end
    endtask

    initial begin
        m_en1 = 0; m_en2 = 0; m_Y = 0; m_p = 0; m_a = 0; m_b = 0;

        // a) reset (also reset has priority over enable)
        step(1, 0, 5, 5);
        step(1, 1, 7, 7);

        // b) accumulation, checked end-to-end against the ideal sum
        ideal = 0;
        step(0, 1, 3, 4);  ideal = ideal + 3*4;
        step(0, 1, 2, 5);  ideal = ideal + 2*5;
        drain;
        check_ideal;       // expect 22

        // c) hold with enable = 0 (non-zero data on the inputs)
        step(0, 0, 9, 9);
        step(0, 0, 100, 100);
        drain;
        check_ideal;       // still 22

        // d) different combinations
        step(0, 1, 10, 20);   ideal = ideal + 10*20;
        step(0, 1, 1, 1);     ideal = ideal + 1*1;
        step(0, 1, 128, 2);   ideal = ideal + 128*2;
        drain;
        check_ideal;

        // e) boundary cases
        step(1, 0, 0, 0);  ideal = 0;
        step(0, 1, 0, 77);
        step(0, 1, 77, 0);
        step(0, 1, 255, 1);    ideal = ideal + 255;
        step(0, 1, 1, 255);    ideal = ideal + 255;
        step(0, 1, 255, 255);  ideal = ideal + 255*255;
        drain;
        check_ideal;

        // throughput: back-to-back enabled operations every cycle
        step(1, 0, 0, 0);  ideal = 0;
        for (i = 0; i < 16; i = i + 1) begin
            step(0, 1, i, i + 1);
            ideal = ideal + i * (i + 1);
        end
        drain;
        check_ideal;

        // f) 1000+ random tests against the pipeline model
        for (i = 0; i < 2000; i = i + 1)
            step(($random % 50) == 0, $random % 2, $random, $random);

        if (errors == 0) $display("PASS: all tests passed");
        else             $display("FAIL: %0d errors", errors);
        $finish;
    end

endmodule
