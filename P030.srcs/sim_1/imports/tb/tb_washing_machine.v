`timescale 1ns/1ps
module tb_washing_machine;
    reg clk,rst_n,start_btn,manual_reset,lock_ack;
    reg door_a,door_b,door_c;
    wire lock_cmd,motor_cmd,alarm_cmd,fault_led;
    wire [2:0] state_out;
    wire [31:0] event_count,fault_count;
    wire [2:0] event_log_index;
    integer errors;

    washing_machine_top #(
        .CYCLE_LIMIT(8),.UNLOCK_LIMIT(3),.WD_LIMIT(12),
        .DEBOUNCE_COUNT(2),.SENSOR_SETTLE(3),.LOG_DEPTH(8),
        .LOCKED_HOLD_CYCLES(2)
    ) dut(
        clk,rst_n,start_btn,manual_reset,lock_ack,
        door_a,door_b,door_c,
        lock_cmd,motor_cmd,alarm_cmd,fault_led,
        state_out,event_count,fault_count,event_log_index);

    always #5 clk=~clk;

    task pulse_start; begin
        start_btn=1; repeat(3) @(posedge clk); start_btn=0; repeat(2) @(posedge clk);
    end endtask

    initial begin
        clk=0;rst_n=0;start_btn=0;manual_reset=0;lock_ack=0;
        door_a=1;door_b=1;door_c=1;errors=0;
        repeat(3) @(posedge clk); rst_n=1;
        repeat(5) @(posedge clk);

        pulse_start;
        repeat(6) @(posedge clk);
        lock_ack=1;
        repeat(2) @(posedge clk);
        if(state_out!==3'd2) begin $display("FAIL WM LOCKED");errors=errors+1;end
        repeat(3) @(posedge clk);
        lock_ack=0;
        repeat(3) @(posedge clk);
        if(state_out!==3'd3) begin $display("FAIL WM RUNNING");errors=errors+1;end

        door_b=0;
        repeat(6) @(posedge clk);
        if(state_out!==3'd7) begin $display("FAIL WM SAFE_HOLD");errors=errors+1;end
        if(motor_cmd!==0) begin $display("FAIL WM motor safety");errors=errors+1;end

        door_b=1;manual_reset=1;repeat(3) @(posedge clk);manual_reset=0;
        repeat(2) @(posedge clk);
        if(state_out!==3'd0) begin $display("FAIL WM recovery");errors=errors+1;end

        if(errors==0)$display("WM UNIT TEST: PASS");else $display("WM UNIT TEST: FAIL %0d",errors);
        $finish;
    end
endmodule
