// P030: 2-flop synchronizer for asynchronous inputs.
module input_sync #(parameter WIDTH=1)(
    input wire clk, input wire rst_n,
    input wire [WIDTH-1:0] async_in,
    output reg [WIDTH-1:0] sync_out
);
    reg [WIDTH-1:0] meta_ff;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin meta_ff <= {WIDTH{1'b0}}; sync_out <= {WIDTH{1'b0}}; end
        else begin meta_ff <= async_in; sync_out <= meta_ff; end
    end
endmodule
