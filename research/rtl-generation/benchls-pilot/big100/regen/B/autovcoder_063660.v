module autovcoder_063660 #(
  parameter GEN1_PIPEWIDTH = 8,
  parameter GEN2_PIPEWIDTH = 16,
  parameter GEN3_PIPEWIDTH = 32,
  parameter GEN4_PIPEWIDTH = 8,
  parameter GEN5_PIPEWIDTH = 8
) (
  input valid_pd,
  input [2:0] gen,
  input linkup,
  input [4:0] numberOfDetectedLanes,
  output sel,
  output reg [63:0] valid,
  output w
);
  reg [6:0] L; reg [6:0] B; reg [7:0] N;
  always @(*) begin
    case (numberOfDetectedLanes)
      5'b00001: L = 7'd1; 5'b00010: L = 7'd2; 5'b00100: L = 7'd4; 5'b01000: L = 7'd8;
      default: L = 7'd16;
    endcase
    case (gen)
      3'd1: B = GEN1_PIPEWIDTH / 8; 3'd2: B = GEN2_PIPEWIDTH / 8; 3'd3: B = GEN3_PIPEWIDTH / 8;
      3'd4: B = GEN4_PIPEWIDTH / 8; 3'd5: B = GEN5_PIPEWIDTH / 8; default: B = 7'd0;
    endcase
    N = B * L;
    if (!linkup || B == 7'd0) valid = 64'd0;
    else if (N >= 8'd64) valid = {64{1'b1}};
    else valid = ({64'd0, 1'b1} << N) - 65'd1;
  end
  assign sel = ~((gen == 3'd1) || (gen == 3'd2));
  assign w = valid_pd & linkup;
endmodule
