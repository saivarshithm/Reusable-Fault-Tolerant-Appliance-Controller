`timescale 1ns/1ps
// P030 Integrated Top
// mode_sel 00 = Washing Machine
// mode_sel 01 = Water Heater
// mode_sel 11 = Invalid / safe fault
// mode_sel 10 = treated as Washing Machine for compatibility; use 00 in the demo.
module p030_top #(
    parameter [63:0] WASH_CYCLE_LIMIT=64'd50_000_000,
    parameter [63:0] WASH_UNLOCK_LIMIT=64'd5_000_000,
    parameter [63:0] WASH_WD_LIMIT=64'd25_000_000,
    parameter [63:0] HEAT_LIMIT=64'd90_000_000_000,
    parameter [63:0] HEATER_COOLDOWN_LIMIT=64'd5_000_000,
    parameter [63:0] HEATER_WD_LIMIT=64'd25_000_000,
    parameter integer DEBOUNCE_COUNT=1_000_000,
    parameter integer SENSOR_SETTLE=3,
    parameter integer LOG_DEPTH=8,
    parameter integer LOCKED_HOLD_CYCLES=2
)(
    input wire clk,input wire rst_n,input wire manual_reset,
    input wire [1:0] mode_sel,input wire start_btn,
    input wire lock_ack,input wire water_level_ok,input wire progress_pulse,
    input wire door_sensor_a,input wire door_sensor_b,input wire door_sensor_c,
    input wire overtemp_a,input wire overtemp_b,input wire overtemp_c,
    output wire primary_cmd,output wire secondary_cmd,output wire alarm_cmd,output wire fault_led,
    output wire [2:0] state_out,output wire [31:0] event_count,output wire [31:0] fault_count
);
    wire heater_sel   = (mode_sel == 2'b01);
    wire invalid_mode = (mode_sel == 2'b11);
    wire wash_sel     = !heater_sel && !invalid_mode;

    // Only the selected appliance is released from reset.
    wire wash_rst_n   = rst_n && wash_sel;
    wire heater_rst_n = rst_n && heater_sel;

    wire w_lock,w_motor,w_alarm,w_fault;
    wire [2:0] w_state;
    wire [31:0] w_events,w_faults;
    wire [$clog2(LOG_DEPTH < 2 ? 2 : LOG_DEPTH)-1:0] w_log;

    wire h_heat,h_recirc,h_alarm,h_fault;
    wire [2:0] h_state;
    wire [31:0] h_events,h_faults;
    wire [$clog2(LOG_DEPTH < 2 ? 2 : LOG_DEPTH)-1:0] h_log;

    washing_machine_top #(
        .CYCLE_LIMIT(WASH_CYCLE_LIMIT), .UNLOCK_LIMIT(WASH_UNLOCK_LIMIT),
        .WD_LIMIT(WASH_WD_LIMIT), .DEBOUNCE_COUNT(DEBOUNCE_COUNT),
        .SENSOR_SETTLE(SENSOR_SETTLE), .LOG_DEPTH(LOG_DEPTH),
        .LOCKED_HOLD_CYCLES(LOCKED_HOLD_CYCLES)
    ) u_wash (
        .clk(clk), .rst_n(wash_rst_n),
        .start_btn_raw(start_btn && wash_sel),
        .manual_reset_raw(manual_reset && wash_sel),
        .lock_ack_raw(lock_ack),
        .door_sensor_a_raw(door_sensor_a), .door_sensor_b_raw(door_sensor_b),
        .door_sensor_c_raw(door_sensor_c),
        .lock_cmd(w_lock), .motor_cmd(w_motor), .alarm_cmd(w_alarm),
        .fault_led(w_fault), .state_out(w_state), .event_count(w_events),
        .fault_count(w_faults), .event_log_index(w_log));

    water_heater_top #(
        .HEAT_LIMIT(HEAT_LIMIT), .COOLDOWN_LIMIT(HEATER_COOLDOWN_LIMIT),
        .WD_LIMIT(HEATER_WD_LIMIT), .DEBOUNCE_COUNT(DEBOUNCE_COUNT),
        .SENSOR_SETTLE(SENSOR_SETTLE), .LOG_DEPTH(LOG_DEPTH)
    ) u_heater (
        .clk(clk), .rst_n(heater_rst_n),
        .start_btn_raw(start_btn && heater_sel),
        .manual_reset_raw(manual_reset && heater_sel),
        .water_level_ok_raw(water_level_ok), .progress_pulse_raw(progress_pulse),
        .overtemp_a_raw(overtemp_a), .overtemp_b_raw(overtemp_b), .overtemp_c_raw(overtemp_c),
        .heater_cmd(h_heat), .recirc_cmd(h_recirc), .alarm_cmd(h_alarm),
        .fault_led(h_fault), .state_out(h_state), .event_count(h_events),
        .fault_count(h_faults), .event_log_index(h_log));

    assign primary_cmd   = invalid_mode ? 1'b0 : (heater_sel ? h_heat : w_lock);
    assign secondary_cmd = invalid_mode ? 1'b0 : (heater_sel ? h_recirc : w_motor);
    assign alarm_cmd     = invalid_mode ? 1'b1 : (heater_sel ? h_alarm : w_alarm);
    assign fault_led     = invalid_mode ? 1'b1 : (heater_sel ? h_fault : w_fault);
    assign state_out     = heater_sel ? h_state : w_state;
    assign event_count   = heater_sel ? h_events : w_events;
    assign fault_count   = heater_sel ? h_faults : w_faults;
endmodule
