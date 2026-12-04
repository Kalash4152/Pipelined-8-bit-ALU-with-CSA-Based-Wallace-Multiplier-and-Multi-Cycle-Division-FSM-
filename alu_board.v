module alu_board (
    input wire CLK100MHZ, btn0, btn1,
    input wire [3:0] sw,
    output reg [7:0] LED
);
    wire reset, press;
    btn_conditioner enter_btn(CLK100MHZ, reset, btn0, , press);
    btn_conditioner reset_btn(CLK100MHZ, 1'b0, btn1, reset, );

    (* ASYNC_REG = "TRUE" *) reg [3:0] sw_meta, sw_sync;
    always @(posedge CLK100MHZ) begin
        sw_meta <= sw;
        sw_sync <= sw_meta;
    end

    // Enter A high, A low, B high, B low, then opcode.
    reg [2:0] field;
    reg [7:0] a, b;
    wire ready, valid, z, c, si, ov;
    wire [15:0] y;
    wire issue = press && field == 4 && ready;
    ALU dut(.clk(CLK100MHZ), .rst(reset), .rs_a(a), .rs_b(b),
            .rs_opcode({4'b0,sw_sync}), .vin(issue), .ready(ready),
            .Y(y), .valid_out(valid), .flg_z(z), .flg_c(c),
            .flg_si(si), .flg_v(ov));
    reg [15:0] result;
    reg [3:0] flags;
    reg completed;
    always @(posedge CLK100MHZ) begin
        if (reset) begin
            field <= 0;
            a <= 0;
            b <= 0;
            result <= 0;
            flags <= 0;
            completed <= 0;
        end else begin
            if (press) begin
                case (field)
                    0: a[7:4] <= sw_sync;
                    1: a[3:0] <= sw_sync;
                    2: b[7:4] <= sw_sync;
                    3: b[3:0] <= sw_sync;
                endcase
                if (field < 4) field <= field + 1'b1;
                else if (issue) field <= 0;
                if (issue) completed <= 0;
            end
            if (valid) begin
                result <= y;
                flags <= {ov,si,c,z};
                completed <= 1;
            end
        end
    end

    // Switch pages without pressing ENTER to inspect the last result.
    always @* begin
        case (sw_sync[1:0])
            0: LED = result[7:0];
            1: LED = result[15:8];
            2: LED = {completed,3'b0,flags};
            3: LED = {5'b0,field};
        endcase
    end
    // Clocked snapshot for the FPGA JTAG capture.
    // [56] completed, [55:48] LED, [47:44] flags of y, [43:28] y,
    // [27:20] B, [19:12] A, [11] valid, [10] ready, [9] issue,
    // [8] reset, [7] press, [6:4] entry field, [3:0] synchronized switches.
    (* MARK_DEBUG = "TRUE", DONT_TOUCH = "TRUE" *) reg [56:0] panel_trace;
    always @(posedge CLK100MHZ)
        panel_trace <= {completed, LED, ov, si, c, z, y, b, a,
                        valid, ready, issue, reset, press, field, sw_sync};
endmodule
module btn_conditioner #(
    parameter COUNT_MAX = 2_000_000   // ~20ms @100MHz
)(
    input  wire clk,
    input  wire rst,
    input  wire btn_raw,

    output wire btn_level,
    output wire btn_pressed
);

    // -------- Synchronizer --------
    (* ASYNC_REG = "TRUE" *) reg ff1 = 0, ff2 = 0;
    always @(posedge clk) begin
        ff1 <= btn_raw;
        ff2 <= ff1;
    end
    wire btn_sync = ff2;


    // -------- Debounce --------
    reg [$clog2(COUNT_MAX+2)-1:0] count = 0;
    reg stable = 0;

    always @(posedge clk) begin
        if (rst) begin
            count  <= 0;
            stable <= 0;
        end
        else begin
            if (btn_sync != stable) begin
                if (count < COUNT_MAX)
                    count <= count + 1;
                else begin
                    stable <= btn_sync;
                    count  <= 0;
                end
            end else begin
                count <= 0;
            end
        end
    end

    assign btn_level = stable;


    // -------- Edge Detect --------
    reg stable_d = 0;

    always @(posedge clk) begin
        if (rst)
            stable_d <= 0;
        else
            stable_d <= stable;
    end

    assign btn_pressed = stable & ~stable_d;

endmodule
