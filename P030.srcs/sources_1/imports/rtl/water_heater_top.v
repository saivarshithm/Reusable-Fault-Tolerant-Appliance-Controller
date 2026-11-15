`timescale 1ns/1ps
// P030 Water Heater Top-Level
module water_heater_top #(
    parameter [63:0] HEAT_LIMIT=64'd90_000_000_000,
    parameter [63:0] COOLDOWN_LIMIT=64'd5_000_000,
    parameter [63:0] WD_LIMIT=64'd25_000_000,
    parameter integer DEBOUNCE_COUNT=1_000_000,
    parameter integer SENSOR_SETTLE=3,
    parameter integer LOG_DEPTH=8
)(
    input wire clk,input wire rst_n,
    input wire start_btn_raw,input wire manual_reset_raw,
    input wire water_level_ok_raw,input wire progress_pulse_raw,
    input wire overtemp_a_raw,input wire overtemp_b_raw,input wire overtemp_c_raw,
    output wire heater_cmd,output wire recirc_cmd,output wire alarm_cmd,output wire fault_led,
    output wire [2:0] state_out,output wire [31:0] event_count,output wire [31:0] fault_count,
    output wire [$clog2(LOG_DEPTH < 2 ? 2 : LOG_DEPTH)-1:0] event_log_index
);
    wire start_in, reset_in, start_btn, manual_reset;
    wire level_sync, progress_sync;
    wire [2:0] temp_sync;
    wire temp_voted, temp_mismatch, wd_fault, heat_done, cool_done;
    wire heater_req, recirc_req, alarm_req, wd_en;
    wire [3:0] event_code;
    wire log_en;

    input_sync #(.WIDTH(1)) u_start_sync (
        .clk(clk), .rst_n(rst_n), .async_in(start_btn_raw), .sync_out(start_in));
    input_sync #(.WIDTH(1)) u_reset_sync (
        .clk(clk), .rst_n(rst_n), .async_in(manual_reset_raw), .sync_out(reset_in));
    debounce #(.COUNT_MAX(DEBOUNCE_COUNT)) u_start_db (
        .clk(clk), .rst_n(rst_n), .async_in(start_in), .debounced(start_btn));
    debounce #(.COUNT_MAX(DEBOUNCE_COUNT)) u_reset_db (
        .clk(clk), .rst_n(rst_n), .async_in(reset_in), .debounced(manual_reset));

    input_sync #(.WIDTH(1)) u_level (
        .clk(clk), .rst_n(rst_n), .async_in(water_level_ok_raw), .sync_out(level_sync));
    input_sync #(.WIDTH(1)) u_progress (
        .clk(clk), .rst_n(rst_n), .async_in(progress_pulse_raw), .sync_out(progress_sync));
    input_sync #(.WIDTH(3)) u_temp (
        .clk(clk), .rst_n(rst_n),
        .async_in({overtemp_c_raw,overtemp_b_raw,overtemp_a_raw}),
        .sync_out(temp_sync));

    sensor_voter #(.SETTLE_CYCLES(SENSOR_SETTLE)) u_vote (
        .clk(clk), .rst_n(rst_n),
        .sensor_a(temp_sync[0]), .sensor_b(temp_sync[1]), .sensor_c(temp_sync[2]),
        .voted(temp_voted), .mismatch_flag(temp_mismatch));

    watchdog #(.WD_LIMIT(WD_LIMIT)) u_watchdog (
        .clk(clk), .rst_n(rst_n), .supervise_en(wd_en), .kick(progress_sync),
        .wd_fault(wd_fault));

    cycle_timer #(.LIMIT(HEAT_LIMIT)) u_heat_timer (
        .clk(clk), .rst_n(rst_n), .timer_en(state_out==3'd5), .timer_done(heat_done));
    cycle_timer #(.LIMIT(COOLDOWN_LIMIT)) u_cool_timer (
        .clk(clk), .rst_n(rst_n), .timer_en(state_out==3'd4), .timer_done(cool_done));

    water_heater_fsm u_fsm (
        .clk(clk), .rst_n(rst_n), .start_btn(start_btn), .manual_reset(manual_reset),
        .water_level_ok(level_sync), .overtemp_voted(temp_voted),
        .sensor_mismatch(temp_mismatch), .wd_fault(wd_fault),
        .heat_timer_done(heat_done), .cooldown_done(cool_done),
        .state(state_out), .heater_req(heater_req), .recirc_req(recirc_req),
        .alarm_req(alarm_req), .wd_supervise_en(wd_en),
        .event_code(event_code), .log_en(log_en));

    wire fault_active = temp_voted || temp_mismatch || wd_fault || (state_out==3'd7);

    water_heater_safe_outputs u_safe (
        .heater_req(heater_req), .recirc_req(recirc_req), .alarm_req(alarm_req),
        .overtemp_voted(temp_voted), .fault_active(fault_active), .rst_n(rst_n),
        .heater_cmd(heater_cmd), .recirc_cmd(recirc_cmd), .alarm_cmd(alarm_cmd));

    assign fault_led = fault_active;

    event_logger #(.DEPTH(LOG_DEPTH), .CODE_WIDTH(4)) u_logger (
        .clk(clk), .rst_n(rst_n), .log_en(log_en), .event_code(event_code),
        .fault_state(fault_active), .wr_ptr(event_log_index),
        .event_count(event_count), .fault_count(fault_count));

`ifndef SYNTHESIS
    p030_heater_assertions u_assert (
        .clk(clk), .rst_n(rst_n), .heater_cmd(heater_cmd),
        .overtemp_voted(temp_voted), .state(state_out));
`endif
endmodule
