`timescale 1ns/1ps
module tb_water_heater;
    reg clk,rst_n,start_btn,manual_reset,water_level_ok,progress;
    reg over_a,over_b,over_c;
    wire heater_cmd,recirc_cmd,alarm_cmd,fault_led;
    wire [2:0] state_out;
    wire [31:0] event_count,fault_count;
    wire [2:0] event_log_index;
    integer errors;

    water_heater_top #(
        .HEAT_LIMIT(8),.COOLDOWN_LIMIT(3),.WD_LIMIT(12),
        .DEBOUNCE_COUNT(2),.SENSOR_SETTLE(3),.LOG_DEPTH(8)
    ) dut(
        clk,rst_n,start_btn,manual_reset,water_level_ok,progress,
        over_a,over_b,over_c,
        heater_cmd,recirc_cmd,alarm_cmd,fault_led,
        state_out,event_count,fault_count,event_log_index);

    always #5 clk=~clk;

    task pulse_start; begin
        start_btn=1; repeat(3) @(posedge clk); start_btn=0; repeat(2) @(posedge clk);
    end endtask

    initial begin
        clk=0;rst_n=0;start_btn=0;manual_reset=0;water_level_ok=1;progress=0;
        over_a=0;over_b=0;over_c=0;errors=0;
        repeat(3) @(posedge clk); rst_n=1;
        repeat(5) @(posedge clk);

        pulse_start;
        repeat(3) @(posedge clk);
        if(state_out!==3'd5) begin $display("FAIL WH HEATING");errors=errors+1;end
        if(heater_cmd!==1) begin $display("FAIL WH heater command");errors=errors+1;end

        // Keep watchdog alive while waiting for the heat timer.
        progress=1; repeat(2) @(posedge clk); progress=0;
        repeat(8) @(posedge clk);
        if(state_out!==3'd6) begin $display("FAIL WH AT_TEMP");errors=errors+1;end
        if(heater_cmd!==0) begin $display("FAIL WH heater should be OFF at AT_TEMP");errors=errors+1;end

        repeat(2) @(posedge clk);
        if(state_out!==3'd4) begin $display("FAIL WH COOLDOWN");errors=errors+1;end
        if(recirc_cmd!==1) begin $display("FAIL WH recirc command");errors=errors+1;end

        repeat(5) @(posedge clk);
        if(state_out!==3'd0) begin $display("FAIL WH IDLE after cooldown");errors=errors+1;end

        pulse_start;
        repeat(2) @(posedge clk);
        over_b=1;over_c=1;
        repeat(6) @(posedge clk);
        if(state_out!==3'd7) begin $display("FAIL WH SAFE_HOLD");errors=errors+1;end
        if(heater_cmd!==0) begin $display("FAIL WH heater safety");errors=errors+1;end

        over_b=0;over_c=0;manual_reset=1;repeat(3) @(posedge clk);manual_reset=0;
        repeat(2) @(posedge clk);
        if(state_out!==3'd0) begin $display("FAIL WH recovery");errors=errors+1;end

        if(errors==0)$display("WH UNIT TEST: PASS");else $display("WH UNIT TEST: FAIL %0d",errors);
        $finish;
    end
endmodule
