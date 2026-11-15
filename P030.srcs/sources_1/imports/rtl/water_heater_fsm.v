`timescale 1ns/1ps
// P030 Water Heater FSM
// 3-bit state encoding:
//   IDLE=0, COOLDOWN=4, HEATING=5, AT_TEMP=6, SAFE_HOLD=7.
// FILL_CHECK is folded into the guarded IDLE -> HEATING transition,
// consistent with the approved 3-bit P030 architecture.
module water_heater_fsm(
    input wire clk, input wire rst_n,
    input wire start_btn, input wire manual_reset, input wire water_level_ok,
    input wire overtemp_voted, input wire sensor_mismatch, input wire wd_fault,
    input wire heat_timer_done, input wire cooldown_done,
    output reg [2:0] state, output reg heater_req, output reg recirc_req,
    output reg alarm_req, output reg wd_supervise_en,
    output reg [3:0] event_code, output reg log_en
);
    localparam [2:0] IDLE=3'd0, COOLDOWN=3'd4, HEATING=3'd5,
                     AT_TEMP=3'd6, SAFE_HOLD=3'd7;
    localparam [3:0] E_NONE=4'd0, E_START=4'd1, E_HEAT=4'd3,
                     E_TEMP=4'd4, E_FAULT=4'd5, E_COOL=4'd6,
                     E_RECOVER=4'd7;

    reg [2:0] next_state;
    wire fault = overtemp_voted || sensor_mismatch || wd_fault;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) state <= IDLE;
        else state <= next_state;
    end

    always @(*) begin
        next_state      = state;
        heater_req      = 1'b0;
        recirc_req      = 1'b0;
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
                    // FILL_CHECK is folded into this guarded transition.
                    if (start_btn && water_level_ok) begin
                        next_state = HEATING;
                        event_code = E_START;
                        log_en     = 1'b1;
                    end
                end

                HEATING: begin
                    heater_req       = 1'b1;
                    wd_supervise_en  = 1'b1;
                    if (heat_timer_done) begin
                        next_state = AT_TEMP;
                        event_code = E_TEMP;
                        log_en     = 1'b1;
                    end
                end

                AT_TEMP: begin
                    // Heater OFF; recirculation/cooldown active.
                    recirc_req = 1'b1;
                    next_state = COOLDOWN;
                    event_code = E_COOL;
                    log_en     = 1'b1;
                end

                COOLDOWN: begin
                    recirc_req = 1'b1;
                    if (cooldown_done) begin
                        next_state = IDLE;
                        event_code = E_NONE;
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
