// P030 Basys 3 four-digit seven-segment display driver.
// Basys 3 display: 4 active-low anodes and 7 active-low segments.
// an[0] is the right-most digit; an[3] is the left-most digit.
module p030_7seg_basys3 #(
    parameter integer REFRESH_BITS = 17
)(
    input wire clk,
    input wire rst_n,
    input wire [3:0] digit0,       // right-most
    input wire [3:0] digit1,
    input wire [3:0] digit2,
    input wire [3:0] digit3,       // left-most
    output wire [6:0] seg,
    output wire [3:0] an,
    output wire dp
);
    reg [REFRESH_BITS-1:0] refresh;
    reg [3:0] active_nibble;
    reg [3:0] an_r;
    reg [6:0] seg_r;



    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            refresh <= {REFRESH_BITS{1'b0}};
        else
            refresh <= refresh + 1'b1;
    end

    always @(*) begin
        an_r = 4'b1111;
        active_nibble = 4'h0;
        case (refresh[REFRESH_BITS-1 -: 2])
            2'd0: begin an_r = 4'b1110; active_nibble = digit0; end
            2'd1: begin an_r = 4'b1101; active_nibble = digit1; end
            2'd2: begin an_r = 4'b1011; active_nibble = digit2; end
            2'd3: begin an_r = 4'b0111; active_nibble = digit3; end
            default: begin an_r = 4'b1111; active_nibble = 4'h0; end
        endcase
    end

    always @(*) begin
        case (active_nibble)
            4'h0: seg_r = 7'b1000000;
            4'h1: seg_r = 7'b1111001;
            4'h2: seg_r = 7'b0100100;
            4'h3: seg_r = 7'b0110000;
            4'h4: seg_r = 7'b0011001;
            4'h5: seg_r = 7'b0010010;
            4'h6: seg_r = 7'b0000010;
            4'h7: seg_r = 7'b1111000;
            4'h8: seg_r = 7'b0000000;
            4'h9: seg_r = 7'b0010000;
            4'hA: seg_r = 7'b0001000;
            4'hB: seg_r = 7'b0000011;
            4'hC: seg_r = 7'b1000110;
            4'hD: seg_r = 7'b0100001;
            4'hE: seg_r = 7'b0000110;
            4'hF: seg_r = 7'b0001110;
            default: seg_r = 7'b1111111;
        endcase
    end

    assign seg = seg_r;
    assign an  = an_r;
    assign dp  = 1'b1; // decimal point OFF (active-low)
endmodule
