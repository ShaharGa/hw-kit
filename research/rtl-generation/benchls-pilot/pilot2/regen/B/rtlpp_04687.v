module rtlpp_04687 #(
  parameter DEVICE_FAMILY = "ARRIAGX"
) (
  input            clk,
  input            reset,
  input      [7:0] alt_dataout,
  input            alt_sync,
  input            alt_disperr,
  input            alt_ctrldetect,
  input            alt_errdetect,
  input            alt_rmfifodatadeleted,
  input            alt_rmfifodatainserted,
  input            alt_runlengthviolation,
  input            alt_patterndetect,
  input            alt_runningdisp,
  output reg [7:0] altpcs_dataout,
  output           altpcs_sync,
  output reg       altpcs_disperr,
  output reg       altpcs_ctrldetect,
  output reg       altpcs_errdetect,
  output reg       altpcs_rmfifodatadeleted,
  output reg       altpcs_rmfifodatainserted,
  output reg       altpcs_carrierdetect
);
  reg [7:0] data_r;
  reg sync_r, dis_r, ctrl_r, err_r, del_r, ins_r, pat_r, rd_r;
  reg L;
  wire ri = alt_runningdisp;
  assign altpcs_sync = sync_r;

  wire k  = ctrl_r;
  wire dn = ~ctrl_r & ~pat_r;
  wire hit_any =
      (data_r == 8'h1C & k & pat_r & err_r & dis_r & ~L)
    | (data_r == 8'hFC & k & pat_r)
    | (data_r == 8'h9C & k & ~pat_r)
    | (data_r == 8'hBC & dn)
    | (data_r == 8'hAC & dn)
    | (data_r == 8'hB4 & dn)
    | (data_r == 8'hA7 & dn & rd_r)
    | (data_r == 8'hA1 & dn & rd_r & L)
    | (data_r == 8'hA2 & dn & rd_r & err_r & ~(dis_r ^ ri))
    | (data_r == 8'h43 & dn)
    | (data_r == 8'h53 & dn)
    | (data_r == 8'h4B & dn)
    | (data_r == 8'h47 & dn & ~rd_r)
    | (data_r == 8'h41 & dn & ~rd_r & L & err_r & (dis_r ^ ri))
    | (data_r == 8'h42 & dn & ~rd_r & err_r & (dis_r ^ ri));
  wire hit = sync_r & hit_any;

  always @(posedge clk or posedge reset) begin
    if (reset) begin
      data_r <= 8'd0; sync_r <= 1'b0; dis_r <= 1'b0; ctrl_r <= 1'b0; err_r <= 1'b0;
      del_r <= 1'b0; ins_r <= 1'b0; pat_r <= 1'b0; rd_r <= 1'b0;
      altpcs_dataout <= 8'd0;
      altpcs_disperr <= 1'b1;
      altpcs_ctrldetect <= 1'b0;
      altpcs_errdetect <= 1'b1;
      altpcs_rmfifodatadeleted <= 1'b0;
      altpcs_rmfifodatainserted <= 1'b0;
      L <= 1'b0;
      altpcs_carrierdetect <= 1'b1;
    end else begin
      data_r <= alt_dataout; sync_r <= alt_sync; dis_r <= alt_disperr; ctrl_r <= alt_ctrldetect;
      err_r <= alt_errdetect; del_r <= alt_rmfifodatadeleted; ins_r <= alt_rmfifodatainserted;
      pat_r <= alt_patterndetect; rd_r <= alt_runningdisp;
      if (alt_sync) begin
        altpcs_dataout <= data_r;
        altpcs_disperr <= dis_r;
        altpcs_ctrldetect <= ctrl_r;
        altpcs_errdetect <= err_r;
        altpcs_rmfifodatadeleted <= del_r;
        altpcs_rmfifodatainserted <= ins_r;
      end else begin
        altpcs_dataout <= 8'd0;
        altpcs_disperr <= 1'b1;
        altpcs_ctrldetect <= 1'b0;
        altpcs_errdetect <= 1'b1;
        altpcs_rmfifodatadeleted <= 1'b0;
        altpcs_rmfifodatainserted <= 1'b0;
      end
      if (~altpcs_carrierdetect | ~alt_sync) L <= 1'b0;
      else if (alt_runlengthviolation) L <= 1'b1;
      altpcs_carrierdetect <= ~hit;
    end
  end
endmodule
