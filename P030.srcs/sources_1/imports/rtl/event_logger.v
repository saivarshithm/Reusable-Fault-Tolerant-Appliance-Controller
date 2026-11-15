// P030 circular evidence logger. Logs explicit events and records each entry
// into SAFE_HOLD exactly once. Power reset clears evidence; manual recovery does not.
module event_logger #(parameter integer DEPTH=8, parameter integer CODE_WIDTH=4)(
    input wire clk,input wire rst_n,input wire log_en,input wire [CODE_WIDTH-1:0] event_code,
    input wire fault_state,
    output reg [$clog2(DEPTH < 2 ? 2 : DEPTH)-1:0] wr_ptr,
    output reg [31:0] event_count,output reg [31:0] fault_count
);
    localparam integer PTR_WIDTH=$clog2(DEPTH < 2 ? 2 : DEPTH);
    reg [CODE_WIDTH-1:0] log_mem[0:DEPTH-1]; reg fault_seen; integer i;
    wire write_fault = fault_state && !fault_seen;
    wire repeat_fault_suppressed = (event_code == 4'd5) && fault_seen;
    wire write_any = (log_en && !repeat_fault_suppressed) || write_fault;
    wire [CODE_WIDTH-1:0] write_code = write_fault ? 4'd5 : event_code;
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin wr_ptr<=0;event_count<=0;fault_count<=0;fault_seen<=0;for(i=0;i<DEPTH;i=i+1)log_mem[i]<=0;end
        else begin
            if(!fault_state) fault_seen<=0;
            if(write_any) begin
                log_mem[wr_ptr]<=write_code;
                if(wr_ptr==DEPTH-1)wr_ptr<=0;else wr_ptr<=wr_ptr+1'b1;
                event_count<=event_count+1;
                if(write_code==4'd5) fault_count<=fault_count+1;
                if(write_fault) fault_seen<=1;
            end
        end
    end
endmodule
