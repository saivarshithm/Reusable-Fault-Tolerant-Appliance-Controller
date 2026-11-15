`timescale 1ns/1ps

// ============================================================================
// P030 Digilent Basys 3 Top-Level Wrapper
// Board: Digilent Basys 3 (XC7A35T-1CPG236-1)
// Clock: 100 MHz onboard oscillator (pin W5)
// ============================================================================

module p030_basys3_top #(
    parameter [63:0] WASH_CYCLE_LIMIT        = 64'd1_500_000_000, // 15 sec @ 100MHz
    parameter [63:0] WASH_UNLOCK_LIMIT       = 64'd300_000_000,   // 3 sec @ 100MHz
    parameter [63:0] WASH_WD_LIMIT           = 64'd3_000_000_000, // 30 sec watchdog allowance for manual BTNR press

    parameter [63:0] HEAT_LIMIT              = 64'd1_000_000_000, // 10 sec @ 100MHz
    parameter [63:0] HEATER_COOLDOWN_LIMIT   = 64'd500_000_000,   // 5 sec @ 100MHz
    parameter [63:0] HEATER_WD_LIMIT         = 64'd3_000_000_000, // 30 sec watchdog allowance for progress pulse

    parameter integer DEBOUNCE_COUNT         = 1_000_000,         // 10ms @ 100MHz
    parameter integer SENSOR_SETTLE          = 3,
    parameter integer LOG_DEPTH              = 8,
    parameter integer LOCKED_HOLD_CYCLES     = 2,
    parameter integer SEG_REFRESH_BITS       = 17
)(
    input wire clk,
    input wire [3:0] btn,
    input wire [7:0] sw,
    output wire [7:0] led,
    output wire [6:0] seg,
    output wire [3:0] an,
    output wire dp
);

    // Active-low internal reset from BTNC (btn[0])
    wire rst_n = ~btn[0];

    // Internal inter-module signals
    wire primary_cmd;
    wire secondary_cmd;
    wire alarm_cmd;
    wire fault_led;

    wire [2:0] state_out;
    wire [31:0] event_count;
    wire [31:0] fault_count;

    wire heater_sel   = (sw[7:6] == 2'b01);
    wire invalid_mode = (sw[7:6] == 2'b11);

    // ------------------------------------------------------------
    // Debug signals for testbench inspection
    // ------------------------------------------------------------
    wire dbg_heater_sel     = heater_sel;
    wire dbg_invalid_mode   = invalid_mode;
    wire [2:0] dbg_state    = state_out;
    wire dbg_primary_cmd    = primary_cmd;
    wire dbg_secondary_cmd  = secondary_cmd;
    wire dbg_alarm_cmd      = alarm_cmd;
    wire dbg_fault_led      = fault_led;
    wire [31:0] dbg_fault_count = fault_count;
    wire [31:0] dbg_event_count = event_count;

    // ------------------------------------------------------------
    // Integrated Controller Top
    // ------------------------------------------------------------
    p030_top #(
        .WASH_CYCLE_LIMIT        (WASH_CYCLE_LIMIT),
        .WASH_UNLOCK_LIMIT       (WASH_UNLOCK_LIMIT),
        .WASH_WD_LIMIT           (WASH_WD_LIMIT),
        .HEAT_LIMIT              (HEAT_LIMIT),
        .HEATER_COOLDOWN_LIMIT   (HEATER_COOLDOWN_LIMIT),
        .HEATER_WD_LIMIT         (HEATER_WD_LIMIT),
        .DEBOUNCE_COUNT          (DEBOUNCE_COUNT),
        .SENSOR_SETTLE           (SENSOR_SETTLE),
        .LOG_DEPTH               (LOG_DEPTH),
        .LOCKED_HOLD_CYCLES      (LOCKED_HOLD_CYCLES)
    ) u_p030_top (
        .clk             (clk),
        .rst_n           (rst_n),
        .manual_reset    (btn[1]),
        .mode_sel        (sw[7:6]),
        .start_btn       (btn[2]),
        .lock_ack        (btn[3]),
        .water_level_ok  (sw[0]),
        .progress_pulse  (btn[3]),
        .door_sensor_a   (sw[1]),
        .door_sensor_b   (sw[2]),
        .door_sensor_c   (sw[3]),
        .overtemp_a      (sw[1]),
        .overtemp_b      (sw[2]),
        .overtemp_c      (sw[3]),
        .primary_cmd     (primary_cmd),
        .secondary_cmd   (secondary_cmd),
        .alarm_cmd       (alarm_cmd),
        .fault_led       (fault_led),
        .state_out       (state_out),
        .event_count     (event_count),
        .fault_count     (fault_count)
    );

    // ------------------------------------------------------------
    // LED Output Assignment
    // led[0] = LD0 = Primary Command (Lock / Heater)
    // led[1] = LD1 = Secondary Command (Motor / Recirculation)
    // led[2] = LD2 = Alarm Command
    // led[3] = LD3 = Fault LED
    // led[4] = LD4 = State Output Bit 0
    // led[5] = LD5 = State Output Bit 1
    // led[6] = LD6 = State Output Bit 2
    // led[7] = LD7 = Heater Mode Selected Indicator
    // ------------------------------------------------------------
    assign led = {
        heater_sel,
        state_out[2:0],
        fault_led,
        alarm_cmd,
        secondary_cmd,
        primary_cmd
    };

    // ------------------------------------------------------------
    // Seven-Segment Display Multiplexer
    // digit0: Fault count low nibble
    // digit1: Fault count high nibble
    // digit2: Appliance state (0-7)
    // digit3: Mode selection (0: WM, 1: WH, 2: WM-compat, 3: INVALID)
    // ------------------------------------------------------------
    p030_7seg_basys3 #(
        .REFRESH_BITS(SEG_REFRESH_BITS)
    ) u_7seg (
        .clk    (clk),
        .rst_n  (rst_n),
        .digit0 (fault_count[3:0]),
        .digit1 (fault_count[7:4]),
        .digit2 ({1'b0, state_out}),
        .digit3 ({2'b00, sw[7:6]}),
        .seg    (seg),
        .an     (an),
        .dp     (dp)
    );

endmodule