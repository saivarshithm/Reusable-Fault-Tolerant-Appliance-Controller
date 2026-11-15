// P030: 2-of-3 majority voter with 3-cycle settling qualification.
module sensor_voter #(parameter integer SETTLE_CYCLES=3)(
    input wire clk, input wire rst_n,
    input wire sensor_a, input wire sensor_b, input wire sensor_c,
    output reg voted, output reg mismatch_flag
);
    wire majority = (sensor_a & sensor_b) | (sensor_b & sensor_c) | (sensor_a & sensor_c);
    wire mismatch = (sensor_a != sensor_b) | (sensor_b != sensor_c) | (sensor_a != sensor_c);
    integer stable_count;
    reg last_majority, last_mismatch;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            voted <= 1'b0; mismatch_flag <= 1'b0; stable_count <= 0;
            last_majority <= 1'b0; last_mismatch <= 1'b0;
        end else if ((majority != last_majority) || (mismatch != last_mismatch)) begin
            last_majority <= majority; last_mismatch <= mismatch; stable_count <= 1;
        end else if (SETTLE_CYCLES <= 1) begin
            voted <= majority; mismatch_flag <= mismatch; stable_count <= 0;
        end else if (stable_count < SETTLE_CYCLES) begin
            stable_count <= stable_count + 1;
            if (stable_count == SETTLE_CYCLES-1) begin
                voted <= majority; mismatch_flag <= mismatch;
            end
        end
    end
endmodule
