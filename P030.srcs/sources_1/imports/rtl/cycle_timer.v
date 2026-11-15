// P030 reusable 64-bit cycle timer.
module cycle_timer #(parameter [63:0] LIMIT=64'd50_000_000)(
 input wire clk,input wire rst_n,input wire timer_en,output reg timer_done);
 reg [63:0] count;
 always @(posedge clk or negedge rst_n) begin
  if(!rst_n)begin count<=0;timer_done<=0;end
  else if(!timer_en)begin count<=0;timer_done<=0;end
  else if(LIMIT<=64'd1)timer_done<=1;
  else if(count>=LIMIT-64'd1)timer_done<=1;
  else begin count<=count+64'd1;timer_done<=0;end
 end
endmodule
