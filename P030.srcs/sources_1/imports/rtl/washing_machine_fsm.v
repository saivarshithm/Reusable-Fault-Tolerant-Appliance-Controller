`timescale 1ns/1ps
// P030 Washing Machine FSM
// State codes: IDLE=0, LOCKING=1, LOCKED=2, RUNNING=3,
// UNLOCK_WAIT=4, SAFE_HOLD=7.
// LOCKED is held for a configurable number of clocks so the state is
// explicitly observable in simulation and on the Basys 3 debug LEDs.
module washing_machine_fsm #(
    parameter integer LOCKED_HOLD_CYCLES = 2
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       start_btn,
    input  wire       manual_reset,
    input  wire       door_closed_voted,
    input  wire       sensor_mismatch,
    input  wire       lock_ack,
    input  wire       wd_fault,
    input  wire       cycle_done,
    input  wire       unlock_done,
    output reg [2:0]  state,
    output reg        lock_req,
    output reg        motor_req,
    output reg        alarm_req,
    output reg        wd_supervise_en,
    output reg [3:0]  event_code,
    output reg        log_en
);
    localparam [2:0] IDLE=3'd0, LOCKING=3'd1, LOCKED=3'd2,
                     RUNNING=3'd3, UNLOCK_WAIT=3'd4, SAFE_HOLD=3'd7;
    localparam [3:0] E_NONE=4'd0, E_START=4'd1, E_LOCK=4'd2,
                     E_RUN=4'd3, E_DONE=4'd4, E_FAULT=4'd5,
                     E_RECOVER=4'd7;

    reg [2:0] next_state;
    integer locked_count;

    wire hazard = sensor_mismatch ||
                   ((!door_closed_voted) &&
                    ((state==LOCKING) || (state==LOCKED) || (state==RUNNING)));
    wire fault = hazard || wd_fault;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state        <= IDLE;
            locked_count <= 0;
        end else begin
            state <= next_state;
            if (state != LOCKED)
                locked_count <= 0;
            else if (LOCKED_HOLD_CYCLES <= 1)
                locked_count <= 1;
            else if (locked_count < LOCKED_HOLD_CYCLES)
                locked_count <= locked_count + 1;
        end
    end

    always @(*) begin
        next_state      = state;
        lock_req        = 1'b0;
        motor_req       = 1'b0;
        alarm_req       = 1'b0;
        wd_supervise_en = 1'b0;
        event_code      = E_NONE;
        log_en          = 1'b0;

        if (fault) begin
            next_state = SAFE_HOLD;
            alarm_req  = 1'b1;
            event_code = E_FAULT;
            log_en     = 1'b1;
        end else begin
            case (state)
                IDLE: begin
                    if (start_btn && door_closed_voted) begin
                        next_state = LOCKING;
                        event_code = E_START;
                        log_en     = 1'b1;
                    end
                end

                LOCKING: begin
                    lock_req        = 1'b1;
                    wd_supervise_en = 1'b1;
                    if (lock_ack && door_closed_voted) begin
                        next_state = LOCKED;
                        event_code = E_LOCK;
                        log_en     = 1'b1;
                    end
                end

                LOCKED: begin
                    lock_req = 1'b1;
                    // Hold LOCKED for the configured number of clocks.
                    if (LOCKED_HOLD_CYCLES <= 1) begin
                        next_state = RUNNING;
                        event_code = E_RUN;
                        log_en     = 1'b1;
                    end else if (locked_count >= LOCKED_HOLD_CYCLES-1) begin
                        next_state = RUNNING;
                        event_code = E_RUN;
                        log_en     = 1'b1;
                    end
                end

                RUNNING: begin
                    lock_req  = 1'b1;
                    motor_req = 1'b1;
                    if (cycle_done) begin
                        next_state = UNLOCK_WAIT;
                        event_code = E_DONE;
                        log_en     = 1'b1;
                    end
                end

                UNLOCK_WAIT: begin
                    if (unlock_done) begin
                        next_state = IDLE;
                        event_code = E_DONE;
                        log_en     = 1'b1;
                    end
                end

                SAFE_HOLD: begin
                    alarm_req = 1'b1;
                    if (manual_reset) begin
                        next_state = IDLE;
                        event_code = E_RECOVER;
                        log_en     = 1'b1;
                    end
                end

                default: begin
                    next_state = SAFE_HOLD;
                    alarm_req  = 1'b1;
                    event_code = E_FAULT;
                    log_en     = 1'b1;
                end
            endcase
        end
    end
endmodule
