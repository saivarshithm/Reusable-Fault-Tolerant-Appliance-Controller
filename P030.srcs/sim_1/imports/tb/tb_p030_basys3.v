`timescale 1ns/1ps

module tb_p030_basys3;

    reg clk;
    reg [3:0] btn;
    reg [7:0] sw;

    wire [7:0] led;
    wire [6:0] seg;
    wire [3:0] an;
    wire dp;

    integer errors;

    // ------------------------------------------------------------
    // Debug signals from the Basys 3 wrapper
    // ------------------------------------------------------------
    wire dbg_heater_sel      = dut.dbg_heater_sel;
    wire dbg_invalid_mode   = dut.dbg_invalid_mode;
    wire [2:0] dbg_state    = dut.dbg_state;
    wire dbg_primary_cmd    = dut.dbg_primary_cmd;
    wire dbg_secondary_cmd  = dut.dbg_secondary_cmd;
    wire dbg_alarm_cmd      = dut.dbg_alarm_cmd;
    wire dbg_fault_led      = dut.dbg_fault_led;
    wire [31:0] dbg_fault_count = dut.dbg_fault_count;
    wire [31:0] dbg_event_count = dut.dbg_event_count;

    // ------------------------------------------------------------
    // DUT
    // Simulation parameters are reduced for faster verification.
    // ------------------------------------------------------------
    p030_basys3_top #(
        .DEBOUNCE_COUNT(2),
        .SENSOR_SETTLE(3),
        .SEG_REFRESH_BITS(3),
        .WASH_CYCLE_LIMIT(64'd8),
        .WASH_UNLOCK_LIMIT(64'd3),
        .WASH_WD_LIMIT(64'd12),
        .HEAT_LIMIT(64'd8),
        .HEATER_COOLDOWN_LIMIT(64'd3),
        .HEATER_WD_LIMIT(64'd12),
        .LOCKED_HOLD_CYCLES(2)
    ) dut (
        .clk(clk),
        .btn(btn),
        .sw(sw),
        .led(led),
        .seg(seg),
        .an(an),
        .dp(dp)
    );

    // ------------------------------------------------------------
    // 100 MHz equivalent simulation clock
    // ------------------------------------------------------------
    always #5 clk = ~clk;

    // ------------------------------------------------------------
    // Push-button pulse
    // idx:
    //   0 = reset
    //   1 = manual recovery
    //   2 = start
    //   3 = lock ACK / progress
    // ------------------------------------------------------------
    task pulse_btn;
        input integer idx;
        input integer cycles;
        begin
            btn[idx] = 1'b1;
            repeat(cycles) @(posedge clk);
            btn[idx] = 1'b0;
            repeat(2) @(posedge clk);
        end
    endtask

    // ------------------------------------------------------------
    // Wait until expected state is observed
    // ------------------------------------------------------------
    task wait_state;
        input [2:0] expected;
        input [127:0] name;
        input integer max_cycles;

        integer i;
        reg found;

        begin
            found = 1'b0;

            for (i = 0; i < max_cycles; i = i + 1) begin
                @(posedge clk);
                #1;

                if (dbg_state === expected) begin
                    found = 1'b1;

                    $display(
                        "PASS %-24s state=%0d",
                        name,
                        expected
                    );

                    i = max_cycles;
                end
            end

            if (!found) begin
                $display(
                    "FAIL %-24s expected=%0d observed=%0d",
                    name,
                    expected,
                    dbg_state
                );

                errors = errors + 1;
            end
        end
    endtask

    // ------------------------------------------------------------
    // LED check
    // ------------------------------------------------------------
    task check_leds;
        input [7:0] expected;
        input [127:0] name;

        begin
            #1;

            if (led !== expected) begin
                $display(
                    "FAIL %-24s LED expected=%02h observed=%02h",
                    name,
                    expected,
                    led
                );

                errors = errors + 1;
            end
            else begin
                $display(
                    "PASS %-24s LED=%02h",
                    name,
                    led
                );
            end
        end
    endtask

    // ------------------------------------------------------------
    // Safety-output check
    // ------------------------------------------------------------
    task check_safe;
        input [127:0] name;

        begin
            #1;

            if ((dbg_fault_led !== 1'b1) ||
                (dbg_primary_cmd !== 1'b0) ||
                (dbg_secondary_cmd !== 1'b0)) begin

                $display(
                    "FAIL %-24s fault=%b primary=%b secondary=%b",
                    name,
                    dbg_fault_led,
                    dbg_primary_cmd,
                    dbg_secondary_cmd
                );

                errors = errors + 1;
            end
            else begin
                $display(
                    "PASS %-24s safe outputs asserted",
                    name
                );
            end
        end
    endtask

    // ------------------------------------------------------------
    // Main test sequence
    // ------------------------------------------------------------
    initial begin

        clk    = 1'b0;
        btn    = 4'b0000;
        sw     = 8'b00000000;
        errors = 0;

        $display("============================================================");
        $display("P030 BASYS 3 INTEGRATED SELF-CHECKING TEST");
        $display("============================================================");

        // ========================================================
        // WASHING MACHINE
        // ========================================================

        // Mode 00 = Washing Machine
        // Sensors = 111 = all door sensors closed/healthy
        sw[7:6] = 2'b00;
        sw[3:1] = 3'b111;
        sw[0]   = 1'b0;

        // Reset
        pulse_btn(0, 3);

        wait_state(
            3'd0,
            "WM IDLE",
            10
        );

        check_leds(
            8'h00,
            "WM IDLE LEDs"
        );

        // Start -> LOCKING
        pulse_btn(2, 3);

        wait_state(
            3'd1,
            "WM LOCKING",
            10
        );

        check_leds(
            8'h11,
            "WM LOCKING LEDs"
        );

        // Lock ACK -> LOCKED
        btn[3] = 1'b1;

        wait_state(
            3'd2,
            "WM LOCKED",
            10
        );

        check_leds(
            8'h21,
            "WM LOCKED LEDs"
        );

        btn[3] = 1'b0;

        // LOCKED -> RUNNING
        wait_state(
            3'd3,
            "WM RUNNING",
            10
        );

        check_leds(
            8'h33,
            "WM RUNNING LEDs"
        );

        // --------------------------------------------------------
        // Washing-machine fault:
        // 110 = sensor disagreement / declared fault
        // --------------------------------------------------------
        sw[3:1] = 3'b110;

        wait_state(
            3'd7,
            "WM SAFE_HOLD",
            10
        );

        // SAFE_HOLD:
        // state=7, fault=1, alarm=1
        // => 0111_1100 = 8'h7C
        check_leds(
            8'h7C,
            "WM SAFE LEDs"
        );

        check_safe(
            "WM SAFE OUTPUTS"
        );

        // Restore sensors and recover
        sw[3:1] = 3'b111;

        pulse_btn(1, 2);

        wait_state(
            3'd0,
            "WM RECOVER",
            10
        );

        // ========================================================
        // WATER HEATER
        // ========================================================

        // Mode 01 = Water Heater
        // Overtemperature inputs = 000 = safe
        // Water level OK = 1
        sw[7:6] = 2'b01;
        sw[3:1] = 3'b000;
        sw[0]   = 1'b1;

        // Reset
        pulse_btn(0, 3);

        wait_state(
            3'd0,
            "WH IDLE",
            10
        );

        check_leds(
            8'h80,
            "WH IDLE LEDs"
        );

        // Start heater
        pulse_btn(2, 3);

        wait_state(
            3'd5,
            "WH HEATING",
            10
        );

        check_leds(
            8'hD1,
            "WH HEATING LEDs"
        );

        // --------------------------------------------------------
        // Heater fault:
        // 011 = two of three overtemperature sensors active
        // --------------------------------------------------------
        sw[3:1] = 3'b011;

        wait_state(
            3'd7,
            "WH SAFE_HOLD",
            10
        );

        // SAFE_HOLD:
        // heater-selected LED7 = 1
        // state=7 -> LED6:4 = 111
        // fault=1 -> LED3 = 1
        // alarm=1 -> LED2 = 1
        // => 1111_1100 = 8'hFC
        check_leds(
            8'hFC,
            "WH SAFE LEDs"
        );

        check_safe(
            "WH SAFE OUTPUTS"
        );

        // Restore temperature sensors and recover
        sw[3:1] = 3'b000;

        pulse_btn(1, 2);

        wait_state(
            3'd0,
            "WH RECOVER",
            10
        );

        // ========================================================
        // INVALID MODE
        // ========================================================

        // SW7:SW6 = 11 is reserved / invalid.
        sw[7:6] = 2'b11;

        repeat(4) @(posedge clk);

        #1;

        if ((dbg_invalid_mode !== 1'b1) ||
            (dbg_fault_led !== 1'b1) ||
            (dbg_primary_cmd !== 1'b0) ||
            (dbg_secondary_cmd !== 1'b0)) begin

            $display(
                "FAIL INVALID MODE behavior"
            );

            errors = errors + 1;
        end
        else begin
            $display(
                "PASS INVALID MODE behavior"
            );
        end

        // Invalid mode:
        // fault=1, alarm=1, state=0
        // => 0000_1100 = 8'h0C
        check_leds(
            8'h0C,
            "INVALID MODE LEDs"
        );

        // ========================================================
        // 7-SEGMENT SANITY CHECK
        // ========================================================

        // Active-low DP:
        // DP = 1 means decimal point OFF.
        if (dp !== 1'b1) begin
            $display(
                "FAIL 7SEG DP should be OFF"
            );

            errors = errors + 1;
        end
        else begin
            $display(
                "PASS 7SEG DP OFF"
            );
        end

        // Allow multiplexing to run and make sure
        // no X/Z values reach the seven-segment outputs.
        repeat(32) @(posedge clk);

        #1;

        if ((^an === 1'bx) ||
            (^seg === 1'bx)) begin

            $display(
                "FAIL 7SEG contains X"
            );

            errors = errors + 1;
        end
        else begin
            $display(
                "PASS 7SEG outputs driven"
            );
        end

        // ========================================================
        // FINAL RESULT
        // ========================================================

        $display("============================================================");

        if (errors == 0) begin
            $display(
                "FINAL RESULT: PASS"
            );
        end
        else begin
            $display(
                "FINAL RESULT: FAIL, errors=%0d",
                errors
            );
        end

        $display("============================================================");

        #20;
        $finish;

    end

endmodule