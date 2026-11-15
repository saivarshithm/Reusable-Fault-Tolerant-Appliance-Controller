// P030 independent safety boundary for washing machine outputs.
module washing_machine_safe_outputs(
    input wire lock_req, input wire motor_req, input wire alarm_req,
    input wire door_closed_voted, input wire fault_active, input wire rst_n,
    output wire lock_cmd, output wire motor_cmd, output wire alarm_cmd
);
    assign lock_cmd  = rst_n && !fault_active && lock_req;
    assign motor_cmd = rst_n && !fault_active && motor_req && door_closed_voted;
    assign alarm_cmd = rst_n && (fault_active || alarm_req);
endmodule
