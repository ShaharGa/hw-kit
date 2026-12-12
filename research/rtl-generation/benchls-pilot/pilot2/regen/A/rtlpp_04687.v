module rtlpp_04687 #(
  parameter DEVICE_FAMILY = "ARRIAGX"
) (
  input  wire       clk,
  input  wire       reset,
  input  wire [7:0] alt_dataout,
  input  wire       alt_sync,
  input  wire       alt_disperr,
  input  wire       alt_ctrldetect,
  input  wire       alt_errdetect,
  input  wire       alt_rmfifodatadeleted,
  input  wire       alt_rmfifodatainserted,
  input  wire       alt_runlengthviolation,
  input  wire       alt_patterndetect,
  input  wire       alt_runningdisp,
  output reg  [7:0] altpcs_dataout,
  output wire       altpcs_sync,
  output reg        altpcs_disperr,
  output reg        altpcs_ctrldetect,
  output reg        altpcs_errdetect,
  output reg        altpcs_rmfifodatadeleted,
  output reg        altpcs_rmfifodatainserted,
  output reg        altpcs_carrierdetect
);
  reg [7:0] D;
  reg S, DE, C, E, RDEL, RINS, P, RD;
  reg L;
  wire R = alt_runningdisp;
  assign altpcs_sync = S;

  wire cp0 = ~C & ~P;
  wire kill = S & (
       (D == 8'h1C & C & E & DE & P & ~L)
    | (D == 8'hFC & C & P)
    | (D == 8'h9C & C & ~P)
    | (D == 8'hBC & cp0) | (D == 8'hAC & cp0) | (D == 8'hB4 & cp0)
    | (D == 8'hA7 & cp0 & RD)
    | (D == 8'hA1 & cp0 & RD & L)
    | (D == 8'hA2 & cp0 & RD & E & (DE == R))
    | (D == 8'h43 & cp0) | (D == 8'h53 & cp0) | (D == 8'h4B & cp0)
    | (D == 8'h47 & cp0 & ~RD)
    | (D == 8'h41 & cp0 & ~RD & L & E & (DE == ~R))
    | (D == 8'h42 & cp0 & ~RD & E & (DE == ~R)) );

  always @(posedge clk or posedge reset) begin
    if (reset) begin
      D <= 8'd0; S <= 1'b0; DE <= 1'b0; C <= 1'b0; E <= 1'b0;
      RDEL <= 1'b0; RINS <= 1'b0; P <= 1'b0; RD <= 1'b0;
      altpcs_dataout <= 8'd0; altpcs_disperr <= 1'b1; altpcs_ctrldetect <= 1'b0;
      altpcs_errdetect <= 1'b1; altpcs_rmfifodatadeleted <= 1'b0; altpcs_rmfifodatainserted <= 1'b0;
      L <= 1'b0;
      altpcs_carrierdetect <= 1'b1;
    end else begin
      D <= alt_dataout; S <= alt_sync; DE <= alt_disperr; C <= alt_ctrldetect;
      E <= alt_errdetect; RDEL <= alt_rmfifodatadeleted; RINS <= alt_rmfifodatainserted;
      P <= alt_patterndetect; RD <= alt_runningdisp;
      if (!alt_sync) begin
        altpcs_dataout <= 8'd0; altpcs_disperr <= 1'b1; altpcs_ctrldetect <= 1'b0;
        altpcs_errdetect <= 1'b1; altpcs_rmfifodatadeleted <= 1'b0; altpcs_rmfifodatainserted <= 1'b0;
      end else begin
        altpcs_dataout <= D; altpcs_disperr <= DE; altpcs_ctrldetect <= C;
        altpcs_errdetect <= E; altpcs_rmfifodatadeleted <= RDEL; altpcs_rmfifodatainserted <= RINS;
      end
      if (!altpcs_carrierdetect || !alt_sync) L <= 1'b0;
      else if (alt_runlengthviolation) L <= 1'b1;
      altpcs_carrierdetect <= ~kill;
    end
  end
endmodule
