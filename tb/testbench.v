`timescale 1ns/1ps
module tb_lat2;
    reg clk = 0, reset, enable;
    reg [7:0] A, B;
    wire [19:0] Y;
    mac8 dut (.clk(clk), .reset(reset), .enable(enable), .A(A), .B(B), .Y(Y));
    always #5 clk = ~clk;

    // reference: one product register, then accumulate (latency 2)
    reg [15:0] q1_p; reg q1_en; reg [19:0] m_Y;
    reg [19:0] ideal;
    integer errors = 0, i;

    task step(input r, input en, input [7:0] a, input [7:0] b);
        begin
            reset = r; enable = en; A = a; B = b;
            if (r) begin q1_en = 0; m_Y = 0; end
            else begin
                if (q1_en) m_Y = m_Y + q1_p;
                q1_p = a * b; q1_en = en;
            end
            @(posedge clk); #1;
            if (Y !== m_Y) begin
                errors = errors + 1;
                $display("FAIL: rst=%b en=%b A=%0d B=%0d Y=%0d expected=%0d", r, en, a, b, Y, m_Y);
            end
        end
    endtask
    task drain; begin step(0,0,0,0); step(0,0,0,0); end endtask
    task check_ideal; begin
        if (Y !== ideal) begin errors = errors + 1; $display("FAIL (end-to-end): Y=%0d ideal=%0d", Y, ideal); end
    end endtask

    initial begin
        q1_en = 0; q1_p = 0; m_Y = 0;
        step(1,0,5,5); step(1,1,7,7);                       // reset, reset beats enable
        ideal = 0;
        step(0,1,3,4);  ideal = ideal + 12;
        step(0,1,2,5);  ideal = ideal + 10;
        drain; check_ideal;                                 // 22
        step(0,0,9,9); step(0,0,100,100); drain; check_ideal;   // hold
        step(0,1,10,20); ideal = ideal + 200;
        step(0,1,1,1);   ideal = ideal + 1;
        step(0,1,128,2); ideal = ideal + 256;
        step(0,1,17,240);ideal = ideal + 17*240;
        drain; check_ideal;
        step(1,0,0,0); ideal = 0;                           // boundaries
        step(0,1,0,77); step(0,1,77,0);
        step(0,1,255,1);   ideal = ideal + 255;
        step(0,1,1,255);   ideal = ideal + 255;
        step(0,1,255,255); ideal = ideal + 65025;
        drain; check_ideal;
        step(1,0,0,0); ideal = 0;                           // throughput
        for (i = 0; i < 16; i = i + 1) begin step(0,1,i,i+1); ideal = ideal + i*(i+1); end
        drain; check_ideal;
        // enable toggling with changing data: catches prod_reg hold / enable alignment bugs
        step(1,0,0,0); ideal = 0;
        step(0,1,50,50); ideal = ideal + 2500;
        step(0,0,200,200);
        step(0,1,7,9);   ideal = ideal + 63;
        step(0,0,255,255);
        drain; check_ideal;
        for (i = 0; i < 3000; i = i + 1)
            step(($random % 50) == 0, $random % 2, $random, $random);
        if (errors == 0) $display("PASS: all tests passed");
        else $display("FAIL: %0d errors", errors);
        $finish;
    end
endmodule
