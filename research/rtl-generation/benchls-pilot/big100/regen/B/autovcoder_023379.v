module autovcoder_023379 (
  input CLK,
  input nRST,
  input [27:0] CHARACTER_IN,
  output [15:0] FREQUENT_OUT
);
  reg [11:0] cnt;
  reg [3:0] tc, f1, f2, f3, f4;
  wire [11:0] cm1 = cnt - 12'd1;
  wire [2:0] k = cm1[3:1];
  wire [3:0] nib = CHARACTER_IN >> ({k, 2'b00});
  always @(posedge CLK or negedge nRST) begin
    if (!nRST) begin
      cnt <= 12'd1; tc <= 4'd0; f1 <= 4'd0; f2 <= 4'd0; f3 <= 4'd0; f4 <= 4'd0;
    end else if (cnt < 12'd15) begin
      cnt <= cnt + 12'd1;
      if (cnt >= 12'd1 && cnt <= 12'd14) begin
        tc <= nib;
        if (!cnt[0]) begin
          case (tc)
            4'hA: f1 <= f1 + 4'd1;
            4'hB: f2 <= f2 + 4'd1;
            4'hC: f3 <= f3 + 4'd1;
            4'hD: f4 <= f4 + 4'd1;
            default: ;
          endcase
        end
      end
    end
  end
  assign FREQUENT_OUT = {f4, f3, f2, f1};
endmodule
