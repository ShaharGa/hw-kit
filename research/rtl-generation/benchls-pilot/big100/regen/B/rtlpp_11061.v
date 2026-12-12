module rtlpp_11061 (
  input clk, input reset_n,
  input [3:0] address, input begintransfer, input write,
  input [31:0] writedata,
  output reg [31:0] readdata
);
  reg [63:0] tc0, tc1, tc2, tc3, ec0, ec1, ec2, ec3;
  reg [3:0] en;
  wire ws = write & begintransfer;
  wire [3:0] stop, go;
  assign stop[0] = ws & (address == 4'd0);
  assign stop[1] = ws & (address == 4'd4);
  assign stop[2] = ws & (address == 4'd8);
  assign stop[3] = ws & (address == 4'd12);
  assign go[0] = ws & (address == 4'd1);
  assign go[1] = ws & (address == 4'd5);
  assign go[2] = ws & (address == 4'd9);
  assign go[3] = ws & (address == 4'd13);
  wire grst = stop[0] & writedata[0];
  wire genb = en[0] | go[0];
  reg [31:0] mux;
  always @(*) begin
    case (address)
      4'd0: mux = tc0[31:0];  4'd1: mux = tc0[63:32]; 4'd2: mux = ec0[31:0];
      4'd4: mux = tc1[31:0];  4'd5: mux = tc1[63:32]; 4'd6: mux = ec1[31:0];
      4'd8: mux = tc2[31:0];  4'd9: mux = tc2[63:32]; 4'd10: mux = ec2[31:0];
      4'd12: mux = tc3[31:0]; 4'd13: mux = tc3[63:32]; 4'd14: mux = ec3[31:0];
      default: mux = 32'd0;
    endcase
  end
  integer k;
  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      tc0 <= 64'd0; tc1 <= 64'd0; tc2 <= 64'd0; tc3 <= 64'd0;
      ec0 <= 64'd0; ec1 <= 64'd0; ec2 <= 64'd0; ec3 <= 64'd0;
      en <= 4'd0; readdata <= 32'd0;
    end else begin
      readdata <= mux;
      if (grst) begin
        tc0 <= 64'd0; tc1 <= 64'd0; tc2 <= 64'd0; tc3 <= 64'd0;
        ec0 <= 64'd0; ec1 <= 64'd0; ec2 <= 64'd0; ec3 <= 64'd0;
      end else begin
        if (en[0] & genb) tc0 <= tc0 + 64'd1;
        if (en[1] & genb) tc1 <= tc1 + 64'd1;
        if (en[2] & genb) tc2 <= tc2 + 64'd1;
        if (en[3] & genb) tc3 <= tc3 + 64'd1;
        if (go[0] & genb) ec0 <= ec0 + 64'd1;
        if (go[1] & genb) ec1 <= ec1 + 64'd1;
        if (go[2] & genb) ec2 <= ec2 + 64'd1;
        if (go[3] & genb) ec3 <= ec3 + 64'd1;
      end
      for (k = 0; k < 4; k = k + 1)
        if (stop[k] | grst) en[k] <= 1'b0;
        else if (go[k]) en[k] <= 1'b1;
    end
  end
endmodule
