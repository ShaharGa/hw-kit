module autovcoder_063660 #(
  parameter GEN1_PIPEWIDTH = 8, parameter GEN2_PIPEWIDTH = 16, parameter GEN3_PIPEWIDTH = 32,
  parameter GEN4_PIPEWIDTH = 8, parameter GEN5_PIPEWIDTH = 8
) (
  input valid_pd, input [2:0] gen, input linkup, input [4:0] numberOfDetectedLanes,
  output sel, output [63:0] valid, output w
);
  reg [4:0] lf; reg [5:0] wf; reg [7:0] n; reg [63:0] mask;
  always @(*) begin
    case (numberOfDetectedLanes)
      5'd1: lf = 5'd1; 5'd2: lf = 5'd2; 5'd4: lf = 5'd4; 5'd8: lf = 5'd8; default: lf = 5'd16;
    endcase
    case (gen)
      3'd1: wf = GEN1_PIPEWIDTH/8; 3'd2: wf = GEN2_PIPEWIDTH/8; 3'd3: wf = GEN3_PIPEWIDTH/8;
      3'd4: wf = GEN4_PIPEWIDTH/8; 3'd5: wf = GEN5_PIPEWIDTH/8; default: wf = 6'd0;
    endcase
    n = lf * wf;
    if (n >= 8'd64) mask = {64{1'b1}};
    else mask = ({64'd0, 1'b1} << n) - 65'd1;
  end
  assign valid = linkup ? mask : 64'd0;
  assign w = valid_pd & linkup;
  assign sel = ~((gen == 3'd1) | (gen == 3'd2));
endmodule
