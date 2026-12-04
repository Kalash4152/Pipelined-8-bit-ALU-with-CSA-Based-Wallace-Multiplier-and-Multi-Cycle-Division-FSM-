`timescale 1ns/1ps
module tb_board;
    reg clk=0, enter=0, reset=0;
    reg [3:0] sw=0;
    wire [7:0] led;
    always #5 clk=~clk;
    alu_board dut(clk,enter,reset,sw,led);
    defparam dut.enter_btn.COUNT_MAX=3, dut.reset_btn.COUNT_MAX=3;
    task ticks(input integer n);
        repeat(n) @(negedge clk);
    endtask
    task button(input [3:0] value);
        begin
            sw=value; ticks(4);
            enter=1; ticks(1); enter=0; ticks(2); // contact bounce
            enter=1; ticks(45); enter=0; ticks(10);
        end
    endtask
    task check_led(input [7:0] expected);
        if (led !== expected) $fatal(1,"sw=%x expected LED=%h actual=%h",sw,expected,led);
    endtask
    integer i;
    initial begin
        ticks(5); reset=1; ticks(12); reset=0; ticks(12);
        check_led(0);
        button(4'hf); button(4'hf); button(4'hf); button(4'hf); button(7);
        sw=0; ticks(4); check_led(8'h01);
        sw=1; ticks(4); check_led(8'hfe);
        sw=2; ticks(4); check_led(8'h84);
        button(0); button(7); button(0); button(3); button(8);
        sw=0; ticks(4); check_led(2);
        sw=1; ticks(4); check_led(1);
        sw=0; reset=1; ticks(12); check_led(0);
        $display("PASS board input sequence, output readout, and reset");
        $finish;
    end
endmodule
