// P030 independent safety boundary for water heater outputs.
// Hazardous heater output is independently vetoed when reset, fault,
// or voted overtemperature conditions are active.
module water_heater_safe_outputs(
    input wire heater_req,
    input wire recirc_req,
    input wire alarm_req,
    input wire overtemp_voted,
    input wire fault_active,
    input wire rst_n,

    output wire heater_cmd,
    output wire recirc_cmd,
    output wire alarm_cmd
);

    assign heater_cmd =
        rst_n &&
        !fault_active &&
        heater_req &&
        !overtemp_voted;

    assign recirc_cmd =
        rst_n &&
        !fault_active &&
        recirc_req;

    assign alarm_cmd =
        rst_n &&
        (fault_active || alarm_req);

endmodule