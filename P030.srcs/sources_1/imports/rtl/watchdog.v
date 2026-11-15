// P030 reusable 64-bit watchdog. A kick resets supervision age.
module watchdog #(parameter [63:0] WD_LIMIT=64'd25_000_000)(
 input wire clk,input wire rst_n,input wire supervise_en,input wire kick,output reg wd_fault);
 reg [63:0] count;
 always @(posedge clk or negedge rst_n) begin
  if(!rst_n)begin count<=0;wd_fault<=0;end
  else if(!supervise_en)begin count<=0;wd_fault<=0;end
  else if(kick)begin count<=0;wd_fault<=0;end
  else if(WD_LIMIT<=64'd1)wd_fault<=1;
  else if(count>=WD_LIMIT-64'd1)wd_fault<=1;
  else count<=count+64'd1;
 end
endmodule
