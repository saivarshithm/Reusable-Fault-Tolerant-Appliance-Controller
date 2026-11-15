`timescale 1ns/1ps

// P030 Washing Machine Top-Level

module washing_machine_top #(
    parameter [63:0] CYCLE_LIMIT = 64'd50_000_000,
    parameter [63:0] UNLOCK_LIMIT = 64'd5_000_000,
    parameter [63:0] WD_LIMIT = 64'd25_000_000,

    parameter integer DEBOUNCE_COUNT = 1_000_000,
    parameter integer SENSOR_SETTLE = 3,
    parameter integer LOG_DEPTH = 8,
    parameter integer LOCKED_HOLD_CYCLES = 2
)(
    input wire clk,
    input wire rst_n,

    input wire start_btn_raw,
    input wire manual_reset_raw,
    input wire lock_ack_raw,

    input wire door_sensor_a_raw,
    input wire door_sensor_b_raw,
    input wire door_sensor_c_raw,

    output wire lock_cmd,
    output wire motor_cmd,
    output wire alarm_cmd,
    output wire fault_led,

    output wire [2:0] state_out,

    output wire [31:0] event_count,
    output wire [31:0] fault_count,

    output wire [$clog2(LOG_DEPTH < 2 ? 2 : LOG_DEPTH)-1:0]
        event_log_index
);


    // ============================================================
    // SYNCHRONIZED INPUTS
    // ============================================================

    wire start_in;
    wire reset_in;
    wire lock_ack_sync;

    wire [2:0] door_sync;


    input_sync #(
        .WIDTH(1)
    ) u_start_sync (
        .clk       (clk),
        .rst_n     (rst_n),
        .async_in  (start_btn_raw),
        .sync_out  (start_in)
    );


    input_sync #(
        .WIDTH(1)
    ) u_reset_sync (
        .clk       (clk),
        .rst_n     (rst_n),
        .async_in  (manual_reset_raw),
        .sync_out  (reset_in)
    );


    input_sync #(
        .WIDTH(1)
    ) u_lock_ack (
        .clk       (clk),
        .rst_n     (rst_n),
        .async_in  (lock_ack_raw),
        .sync_out  (lock_ack_sync)
    );


    input_sync #(
        .WIDTH(3)
    ) u_door_sync (
        .clk       (clk),
        .rst_n     (rst_n),

        .async_in  ({
            door_sensor_c_raw,
            door_sensor_b_raw,
            door_sensor_a_raw
        }),

        .sync_out  (door_sync)
    );


    // ============================================================
    // BUTTON DEBOUNCE
    // ============================================================

    wire start_btn;
    wire manual_reset;


    debounce #(
        .COUNT_MAX(DEBOUNCE_COUNT)
    ) u_start_db (
        .clk        (clk),
        .rst_n      (rst_n),
        .async_in   (start_in),
        .debounced  (start_btn)
    );


    debounce #(
        .COUNT_MAX(DEBOUNCE_COUNT)
    ) u_reset_db (
        .clk        (clk),
        .rst_n      (rst_n),
        .async_in   (reset_in),
        .debounced  (manual_reset)
    );


    // ============================================================
    // 2-OF-3 DOOR SENSOR VOTER
    // ============================================================

    wire door_voted;
    wire door_mismatch;


    sensor_voter #(
        .SETTLE_CYCLES(SENSOR_SETTLE)
    ) u_vote (
        .clk            (clk),
        .rst_n          (rst_n),

        .sensor_a       (door_sync[0]),
        .sensor_b       (door_sync[1]),
        .sensor_c       (door_sync[2]),

        .voted          (door_voted),
        .mismatch_flag  (door_mismatch)
    );


    // ============================================================
    // LOCK WATCHDOG
    // ============================================================

    wire wd_fault;
    wire wd_en;


    watchdog #(
        .WD_LIMIT(WD_LIMIT)
    ) u_watchdog (
        .clk          (clk),
        .rst_n        (rst_n),
        .supervise_en (wd_en),
        .kick         (lock_ack_sync),
        .wd_fault     (wd_fault)
    );


    // ============================================================
    // WASH CYCLE TIMER
    // ============================================================

    wire cycle_done;
    wire unlock_done;


    cycle_timer #(
        .LIMIT(CYCLE_LIMIT)
    ) u_cycle_timer (
        .clk       (clk),
        .rst_n     (rst_n),

        .timer_en  (state_out == 3'd3),
        .timer_done(cycle_done)
    );


    cycle_timer #(
        .LIMIT(UNLOCK_LIMIT)
    ) u_unlock_timer (
        .clk       (clk),
        .rst_n     (rst_n),

        .timer_en  (state_out == 3'd4),
        .timer_done(unlock_done)
    );


    // ============================================================
    // FSM
    // ============================================================

    wire lock_req;
    wire motor_req;
    wire alarm_req;

    wire [3:0] event_code;
    wire log_en;


    washing_machine_fsm #(
        .LOCKED_HOLD_CYCLES(LOCKED_HOLD_CYCLES)
    ) u_fsm (

        .clk                (clk),
        .rst_n              (rst_n),

        .start_btn          (start_btn),
        .manual_reset       (manual_reset),

        .door_closed_voted  (door_voted),
        .sensor_mismatch    (door_mismatch),

        .lock_ack           (lock_ack_sync),
        .wd_fault           (wd_fault),

        .cycle_done         (cycle_done),
        .unlock_done        (unlock_done),

        .state              (state_out),

        .lock_req           (lock_req),
        .motor_req          (motor_req),
        .alarm_req          (alarm_req),

        .wd_supervise_en    (wd_en),

        .event_code         (event_code),
        .log_en             (log_en)
    );


    // ============================================================
    // FAULT SUPERVISOR
    //
    // IMPORTANT FIX:
    //
    // Do NOT use:
    //
    //   !door_voted
    //
    // directly as a fault during LOCKING/LOCKED/RUNNING.
    //
    // The sensor voter starts with voted = 0 and requires
    // SENSOR_SETTLE cycles before its output becomes valid.
    //
    // Therefore the old logic could create a false fault
    // immediately after reset.
    //
    // Actual fault sources here are:
    //   1. Three-sensor disagreement
    //   2. Lock watchdog timeout
    //   3. FSM SAFE_HOLD
    // ============================================================

    wire fault_active;

    assign fault_active =
        door_mismatch ||
        wd_fault ||
        (state_out == 3'd7);


    // ============================================================
    // INDEPENDENT SAFETY OUTPUT BOUNDARY
    // ============================================================

    washing_machine_safe_outputs u_safe (

        .lock_req           (lock_req),
        .motor_req          (motor_req),
        .alarm_req          (alarm_req),

        .door_closed_voted  (door_voted),
        .fault_active       (fault_active),
        .rst_n              (rst_n),

        .lock_cmd           (lock_cmd),
        .motor_cmd          (motor_cmd),
        .alarm_cmd          (alarm_cmd)
    );


    assign fault_led = fault_active;


    // ============================================================
    // EVENT LOGGER
    // ============================================================

    event_logger #(
        .DEPTH(LOG_DEPTH),
        .CODE_WIDTH(4)
    ) u_logger (

        .clk          (clk),
        .rst_n        (rst_n),

        .log_en       (log_en),
        .event_code   (event_code),
        .fault_state  (fault_active),

        .wr_ptr       (event_log_index),

        .event_count  (event_count),
        .fault_count  (fault_count)
    );


    // ============================================================
    // SIMULATION-ONLY ASSERTIONS
    // ============================================================

`ifndef SYNTHESIS

    p030_washing_assertions u_assert (

        .clk                (clk),
        .rst_n              (rst_n),

        .motor_cmd          (motor_cmd),
        .door_closed_voted  (door_voted),

        .state              (state_out)
    );

`endif


endmodule