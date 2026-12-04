`timescale 1ns/1ps
// ============================================================================
//  Self-checking testbench for ALU
//    - drives ops respecting the ready/valid handshake
//    - compares DUT result AND flags against an in-TB golden model
//    - directed corner cases + randomized regression
//    - prints PASS/FAIL per case and a final summary; $fatal on any mismatch
//  Run in xsim:  xvlog ALU.v tb_alu.v && xelab -debug typical tb_alu -R
// ============================================================================
module tb_alu;
    reg         clk, rst, vin;
    reg  [7:0]  A, B, opcode;
    wire        ready, valid_out;
    wire [15:0] Y;
    wire        z, c, si, v;

    ALU dut(.clk(clk), .rst(rst), .rs_a(A), .rs_b(B), .rs_opcode(opcode),
            .vin(vin), .ready(ready), .Y(Y), .valid_out(valid_out),
            .flg_z(z), .flg_c(c), .flg_si(si), .flg_v(v));

    // clock
    initial clk = 0;  always #5 clk = ~clk;      // 100 MHz sim clock

    integer errors = 0;
    integer tests  = 0;

    localparam OP_ADD=0,OP_SUB=1,OP_AND=2,OP_OR=3,OP_XOR=4,OP_SHL=5,OP_SHR=6,OP_MUL=7,OP_DIV=8;

    // golden model -> expected Y, carry, overflow
    task ref_model(input [7:0] a,b, input [7:0] op,
                   output [15:0] ey, output ec, output ev);
        reg [8:0] s,d;
        begin
            ey=0; ec=0; ev=0;
            case(op)
              OP_ADD: begin s={1'b0,a}+{1'b0,b}; ey={8'd0,s[7:0]}; ec=s[8];
                            ev=(~(a[7]^b[7]))&(a[7]^s[7]); end
              OP_SUB: begin d={1'b0,a}-{1'b0,b}; ey={8'd0,d[7:0]}; ec=(a<b);
                            ev=(a[7]^b[7])&(a[7]^d[7]); end
              OP_AND: ey={8'd0,(a&b)};
              OP_OR : ey={8'd0,(a|b)};
              OP_XOR: ey={8'd0,(a^b)};
              OP_SHL: begin ey={8'd0,(a<<1)}; ec=a[7]; end
              OP_SHR: begin ey={8'd0,(a>>1)}; ec=a[0]; end
              OP_MUL: ey=a*b;
              OP_DIV: if (b==0) begin ey=16'hFFFF; ev=1; end   // dbz sentinel
                      else       ey={a%b, a/b};
              default: begin ey=16'hFFFF; ev=1; end
            endcase
        end
    endtask

    // issue one op (waits for ready), wait for valid_out, then check
    task check(input [7:0] a,b, input [7:0] op);
        reg [15:0] ey; reg ec, ev; reg ez, esi;
        begin
            ref_model(a,b,op,ey,ec,ev);
            ez  = (ey==16'd0);
            esi = ey[15];
            // wait until DUT can accept
            @(posedge clk); while(!ready) @(posedge clk);
            A<=a; B<=b; opcode<=op; vin<=1;
            @(posedge clk); vin<=0;
            // wait for the result strobe
            while(!valid_out) @(posedge clk);
            tests = tests + 1;
            if (Y!==ey || c!==ec || v!==ev || z!==ez || si!==esi) begin
                errors = errors + 1;
                $display("FAIL op=%0d A=%0d B=%0d | got Y=%0d z=%b c=%b s=%b v=%b | exp Y=%0d z=%b c=%b s=%b v=%b",
                         op,a,b, Y,z,c,si,v, ey,ez,ec,esi,ev);
            end else begin
                $display("PASS op=%0d A=%0d B=%0d -> Y=%0d (z=%b c=%b s=%b v=%b)",op,a,b,Y,z,c,si,v);
            end
        end
    endtask

    integer i;
    reg [7:0] ra, rb, rop;
    initial begin
        rst=1; vin=0; A=0; B=0; opcode=0;
        repeat(3) @(posedge clk);
        rst=0;

        $display("==== DIRECTED CORNER CASES ====");
        check(10, 5,OP_ADD);       // basic add
        check(255,1,OP_ADD);       // unsigned carry out
        check(100,50,OP_ADD);      // signed overflow (+ +  -> -)
        check(20, 8,OP_SUB);       // basic sub
        check(8, 20,OP_SUB);       // borrow
        check(8'h80,1,OP_SUB);     // signed overflow on sub
        check(12,10,OP_AND);
        check(12,10,OP_OR);
        check(12,10,OP_XOR);
        check(8'h81,0,OP_SHL);     // carry from MSB
        check(8'h01,0,OP_SHR);     // carry from LSB
        check(6, 7,OP_MUL);        // 42
        check(255,255,OP_MUL);     // 65025, max product
        check(0, 200,OP_MUL);      // zero
        check(50, 5,OP_DIV);       // 10 r0
        check(255,1,OP_DIV);       // 255 r0, largest quotient
        check(255,2,OP_DIV);       // 127 r1
        check(7, 3,OP_DIV);        // 2 r1
        check(0, 5,OP_DIV);        // 0 r0
        check(50, 0,OP_DIV);       // divide-by-zero -> sentinel

        for (i=9;i<256;i=i+1) check(8'hA5,8'h5A,i[7:0]);

        $display("==== RANDOM REGRESSION (500 vectors) ====");
        for (i=0;i<500;i=i+1) begin
            ra=$random; rb=$random; rop={$random} % 9;
            check(ra,rb,rop);
        end

        $display("================================================");
        $display("TOTAL=%0d  PASS=%0d  FAIL=%0d", tests, tests-errors, errors);
        if (errors==0) $display("RESULT: ALL TESTS PASSED");
        else           $display("RESULT: %0d FAILURES", errors);
        $display("================================================");
        if (errors!=0) $fatal(1,"Testbench detected mismatches");
        $finish;
    end

    // safety timeout
    initial begin #200000; $display("TIMEOUT"); $fatal(1,"timeout"); end
endmodule
