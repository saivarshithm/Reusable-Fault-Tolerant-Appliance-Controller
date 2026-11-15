// P030: parameterized button debounce. Output changes only after COUNT_MAX
// consecutive samples at the new level. Use 1_000_000 at 50 MHz for 20 ms.
module debounce #(parameter integer COUNT_MAX=1_000_000)(
    input wire clk, input wire rst_n, input wire async_in,
    output reg debounced
);
    integer count;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin debounced <= 1'b0; count <= 0; end
        else if (async_in == debounced) count <= 0;
        else if (COUNT_MAX <= 1) begin debounced <= async_in; count <= 0; end
        else if (count >= COUNT_MAX-1) begin debounced <= async_in; count <= 0; end
        else count <= count + 1;
    end
endmodule
