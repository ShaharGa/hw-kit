module origen_128166 #(
  parameter WIDTH = 32,
  parameter DEPTH = 19
) (
  input             clk,
  input             rst,
  input      [31:0] RAM_D_pi,
  output reg [31:0] RAM_D_po,
  output reg [18:0] RAM_A,
  output reg        RAM_D_poe,
  output reg        RAM_WEn,
  output reg        RAM_CENn,
  output reg        RAM_LDn,
  output reg        RAM_OEn,
  output reg        RAM_CE1n,
  output reg        correct
);
  reg [18:0] wc, rc;
  reg en, wcy, rcy, er;
  reg [31:0] c0, c1, c2;
  wire v = ~RAM_OEn & ~RAM_CENn;

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      wc <= 19'd0; rc <= 19'd0; en <= 1'b0; wcy <= 1'b1; rcy <= 1'b0; er <= 1'b0;
      c0 <= 32'd0; c1 <= 32'd0; c2 <= 32'd0; correct <= 1'b1;
      RAM_D_po <= 32'd0; RAM_A <= 19'd0; RAM_D_poe <= 1'b0;
      RAM_WEn <= 1'b1; RAM_CENn <= 1'b1; RAM_LDn <= 1'b1; RAM_OEn <= 1'b1; RAM_CE1n <= 1'b1;
    end else if (!en) begin
      en <= 1'b1;
    end else begin
      if (wc[3:0] == 4'hF) er <= 1'b1;
      if (wcy) begin
        wc <= wc + 19'd1;
        RAM_A <= wc;
        RAM_D_po <= {14'd0, wc[17:0]};
        RAM_D_poe <= 1'b1; RAM_WEn <= 1'b0; RAM_CENn <= 1'b0; RAM_LDn <= 1'b0; RAM_OEn <= 1'b1; RAM_CE1n <= 1'b0;
        wcy <= 1'b0; rcy <= 1'b1;
      end else if (rcy) begin
        if (er) begin
          rc <= rc + 19'd1;
          RAM_A <= rc;
          RAM_D_poe <= 1'b0; RAM_WEn <= 1'b1; RAM_CENn <= 1'b0; RAM_LDn <= 1'b1; RAM_OEn <= 1'b0; RAM_CE1n <= 1'b0;
          c0 <= {14'd0, rc[17:0]}; c1 <= c0; c2 <= c1;
          if (v && (RAM_D_pi != c2)) correct <= 1'b0;
        end
        wcy <= 1'b1; rcy <= 1'b0;
      end
    end
  end
endmodule
