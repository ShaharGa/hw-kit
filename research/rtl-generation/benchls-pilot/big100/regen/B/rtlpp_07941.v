module rtlpp_07941 (
  input clk,
  input reset,
  input [7:0] d,
  input calc,
  input init,
  input d_valid,
  output reg [31:0] crc_reg,
  output reg [7:0] crc
);
  wire [31:0] N;
  assign N[0] = crc_reg[24] ^ crc_reg[30] ^ d[1] ^ d[7];
  assign N[1] = crc_reg[24] ^ crc_reg[25] ^ crc_reg[30] ^ crc_reg[31] ^ d[0] ^ d[1] ^ d[6] ^ d[7];
  assign N[2] = crc_reg[24] ^ crc_reg[25] ^ crc_reg[26] ^ crc_reg[30] ^ crc_reg[31] ^ d[0] ^ d[1] ^ d[5] ^ d[6] ^ d[7];
  assign N[3] = crc_reg[25] ^ crc_reg[26] ^ crc_reg[27] ^ crc_reg[31] ^ d[0] ^ d[4] ^ d[5] ^ d[6];
  assign N[4] = crc_reg[24] ^ crc_reg[26] ^ crc_reg[27] ^ crc_reg[28] ^ crc_reg[30] ^ d[1] ^ d[3] ^ d[4] ^ d[5] ^ d[7];
  assign N[5] = crc_reg[24] ^ crc_reg[25] ^ crc_reg[27] ^ crc_reg[28] ^ crc_reg[29] ^ crc_reg[30] ^ crc_reg[31] ^ d[0] ^ d[1] ^ d[2] ^ d[3] ^ d[4] ^ d[6] ^ d[7];
  assign N[6] = crc_reg[25] ^ crc_reg[26] ^ crc_reg[28] ^ crc_reg[29] ^ crc_reg[30] ^ crc_reg[31] ^ d[0] ^ d[1] ^ d[2] ^ d[3] ^ d[5] ^ d[6];
  assign N[7] = crc_reg[24] ^ crc_reg[26] ^ crc_reg[27] ^ crc_reg[29] ^ crc_reg[31] ^ d[0] ^ d[2] ^ d[4] ^ d[5] ^ d[7];
  assign N[8] = crc_reg[0] ^ crc_reg[24] ^ crc_reg[25] ^ crc_reg[27] ^ crc_reg[28] ^ d[3] ^ d[4] ^ d[6] ^ d[7];
  assign N[9] = crc_reg[1] ^ crc_reg[25] ^ crc_reg[26] ^ crc_reg[28] ^ crc_reg[29] ^ d[2] ^ d[3] ^ d[5] ^ d[6];
  assign N[10] = crc_reg[2] ^ crc_reg[24] ^ crc_reg[26] ^ crc_reg[27] ^ crc_reg[29] ^ d[2] ^ d[4] ^ d[5] ^ d[7];
  assign N[11] = crc_reg[3] ^ crc_reg[24] ^ crc_reg[25] ^ crc_reg[27] ^ crc_reg[28] ^ d[3] ^ d[4] ^ d[6] ^ d[7];
  assign N[12] = crc_reg[4] ^ crc_reg[24] ^ crc_reg[25] ^ crc_reg[26] ^ crc_reg[28] ^ crc_reg[29] ^ crc_reg[30] ^ d[1] ^ d[2] ^ d[3] ^ d[5] ^ d[6] ^ d[7];
  assign N[13] = crc_reg[5] ^ crc_reg[25] ^ crc_reg[26] ^ crc_reg[27] ^ crc_reg[29] ^ crc_reg[30] ^ crc_reg[31] ^ d[0] ^ d[1] ^ d[2] ^ d[4] ^ d[5] ^ d[6];
  assign N[14] = crc_reg[6] ^ crc_reg[26] ^ crc_reg[27] ^ crc_reg[28] ^ crc_reg[30] ^ crc_reg[31] ^ d[0] ^ d[1] ^ d[3] ^ d[4] ^ d[5];
  assign N[15] = crc_reg[7] ^ crc_reg[27] ^ crc_reg[28] ^ crc_reg[29] ^ crc_reg[31] ^ d[0] ^ d[2] ^ d[3] ^ d[4];
  assign N[16] = crc_reg[8] ^ crc_reg[24] ^ crc_reg[28] ^ crc_reg[29] ^ d[2] ^ d[3] ^ d[7];
  assign N[17] = crc_reg[9] ^ crc_reg[25] ^ crc_reg[29] ^ crc_reg[30] ^ d[1] ^ d[2] ^ d[6];
  assign N[18] = crc_reg[10] ^ crc_reg[26] ^ crc_reg[30] ^ crc_reg[31] ^ d[0] ^ d[1] ^ d[5];
  assign N[19] = crc_reg[11] ^ crc_reg[27] ^ crc_reg[31] ^ d[0] ^ d[4];
  assign N[20] = crc_reg[12] ^ crc_reg[28] ^ d[3];
  assign N[21] = crc_reg[13] ^ crc_reg[29] ^ d[2];
  assign N[22] = crc_reg[14] ^ crc_reg[24] ^ d[7];
  assign N[23] = crc_reg[15] ^ crc_reg[24] ^ crc_reg[25] ^ crc_reg[30] ^ d[1] ^ d[6] ^ d[7];
  assign N[24] = crc_reg[16] ^ crc_reg[25] ^ crc_reg[26] ^ crc_reg[31] ^ d[0] ^ d[5] ^ d[6];
  assign N[25] = crc_reg[17] ^ crc_reg[26] ^ crc_reg[27] ^ d[4] ^ d[5];
  assign N[26] = crc_reg[18] ^ crc_reg[24] ^ crc_reg[27] ^ crc_reg[28] ^ crc_reg[30] ^ d[1] ^ d[3] ^ d[4] ^ d[7];
  assign N[27] = crc_reg[19] ^ crc_reg[25] ^ crc_reg[28] ^ crc_reg[29] ^ crc_reg[31] ^ d[0] ^ d[2] ^ d[3] ^ d[6];
  assign N[28] = crc_reg[20] ^ crc_reg[26] ^ crc_reg[29] ^ crc_reg[30] ^ d[1] ^ d[2] ^ d[5];
  assign N[29] = crc_reg[21] ^ crc_reg[27] ^ crc_reg[30] ^ crc_reg[31] ^ d[0] ^ d[1] ^ d[4];
  assign N[30] = crc_reg[22] ^ crc_reg[28] ^ crc_reg[31] ^ d[0] ^ d[3];
  assign N[31] = crc_reg[23] ^ crc_reg[29] ^ d[2];
  initial begin crc_reg = 32'hFFFFFFFF; crc = 8'hFF; end
  always @(posedge clk or posedge reset) begin
    if (reset) begin
      crc_reg <= 32'hFFFFFFFF; crc <= 8'hFF;
    end else if (init) begin
      crc_reg <= 32'hFFFFFFFF; crc <= 8'hFF;
    end else if (calc & d_valid) begin
      crc_reg <= N;
      crc <= ~{N[24], N[25], N[26], N[27], N[28], N[29], N[30], N[31]};
    end else if (~calc & d_valid) begin
      crc_reg <= {crc_reg[23:0], 8'hFF};
      crc <= ~{crc_reg[16], crc_reg[17], crc_reg[18], crc_reg[19], crc_reg[20], crc_reg[21], crc_reg[22], crc_reg[23]};
    end
  end
endmodule
