// P030 simulation-only safety assertions.
`ifndef SYNTHESIS
module p030_washing_assertions(
    input wire clk,input wire rst_n,input wire motor_cmd,
    input wire door_closed_voted,input wire [2:0] state);
    always @(posedge clk) begin
        if (rst_n) begin
            if (motor_cmd && !door_closed_voted)
                $error("P030 WM: motor ON while voted door is open");
            if ((state == 3'd7) && motor_cmd)
                $error("P030 WM: motor ON in SAFE_HOLD");
        end
    end
endmodule

module p030_heater_assertions(
    input wire clk,input wire rst_n,input wire heater_cmd,
    input wire overtemp_voted,input wire [2:0] state);
    always @(posedge clk) begin
        if (rst_n) begin
            if (heater_cmd && overtemp_voted)
                $error("P030 WH: heater ON with overtemperature vote");
            if ((state == 3'd7) && heater_cmd)
                $error("P030 WH: heater ON in SAFE_HOLD");
        end
    end
endmodule
`endif
