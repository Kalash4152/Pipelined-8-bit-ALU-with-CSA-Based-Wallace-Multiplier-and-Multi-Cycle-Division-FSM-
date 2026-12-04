`timescale 1ns/1ps
module tb_alu_adjacent;
    reg clk = 0, rst = 1, vin = 0;
    reg [7:0] a = 0, b = 0, op = 0;
    wire ready, valid, z, c, sign, error_flag;
    wire [15:0] y;
    reg [19:0] expected[0:255];
    integer queued = 0, received = 0;
    integer burst;
    always #5 clk = ~clk;

    ALU dut(.clk(clk), .rst(rst), .rs_a(a), .rs_b(b), .rs_opcode(op), .vin(vin),
        .ready(ready), .valid_out(valid), .Y(y), .flg_z(z), .flg_c(c),
        .flg_si(sign), .flg_v(error_flag));

    always @(negedge clk) if (valid) begin
        if (received >= queued || {error_flag, sign, c, z, y} !== expected[received])
            $fatal(1,"output %0d got %05h expected %05h", received,
                {error_flag, sign, c, z, y}, expected[received]);
        received = received + 1;
    end

    task send(input [7:0] x, divisor, opcode);
        begin
            @(negedge clk);
            a=x; b=divisor; op=opcode; vin=1;
            @(posedge clk);
            while (!ready) @(posedge clk);
        end
    endtask

    task expect_op(input [7:0] x, divisor, opcode, input [19:0] answer);
        begin
            expected[queued] = answer;
            queued = queued + 1;
            send(x, divisor, opcode);
        end
    endtask

    task abort_op(input [7:0] opcode);
        begin
            send(13, 3, opcode);
            @(negedge clk);
            if (ready !== 0) $fatal(1,"op %0d did not start", opcode);
            vin=0;
            #1 rst=1;
            #1;
            if (ready !== 0 || valid !== 0 || y !== 0)
                $fatal(1,"reset did not clear the interface");
            repeat (2) @(negedge clk);
            rst=0;
            repeat (12) @(negedge clk);
            if (ready !== 1 || received != queued)
                $fatal(1,"reset left an outstanding op");
            expect_op(4, 5, 0, 20'h00009);
            @(negedge clk); vin=0;
            repeat (5) @(negedge clk);
            if (received != queued) $fatal(1,"lost first post-reset result");
        end
    endtask

    initial begin
        repeat (2) @(negedge clk);
        rst=0;
        for (burst=0; burst<32; burst=burst+1) begin
            expect_op(4,5,0,20'h00009);
            expect_op(8,0,8,20'hCFFFF);
            expect_op(7,6,7,20'h0002A);
            expect_op(8,5,1,20'h00003);
            expect_op(7,3,8,20'h00102);
            expect_op(0,0,255,20'hCFFFF);
            expect_op(255,1,0,20'h30000);
        end
        @(negedge clk); vin=0;
        repeat (20) @(negedge clk);
        if (received != queued) $fatal(1,"lost transaction");
        abort_op(7);
        abort_op(8);
        $display("PASS %0d ordered ALU results plus reset during multiply and divide", received);
        $finish;
    end
    initial #30000 $fatal(1,"timeout");
endmodule
