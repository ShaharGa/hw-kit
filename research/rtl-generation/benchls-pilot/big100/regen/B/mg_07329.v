module mg_07329 (
  input clk, input clk7_en, input clk7n_en, input blk,
  input c1, input c3, input vpa, input dbr, input dbs, input xbs, input nrdy, input cck,
  input cpu_speed, input _as, input _lds, input _uds, input r_w, input _cpu_reset,
  input cpu_halt, input host_cs, input host_we,
  input [9:0] eclk,
  input [3:0] memory_config,
  input [23:1] address, input [23:1] host_adr,
  input [15:0] cpudatain, input [15:0] data_in, input [15:0] host_wdat,
  input [1:0] host_bs,
  output bls, output reg turbo, output _dtack, output rd, output hwr, output lwr, output host_ack,
  output [23:1] address_out,
  output [15:0] data, output [15:0] data_out, output [15:0] host_rdat
);
  reg halt = 1'b0;
  reg lvpa, vma, lr_w, l_as, l_dt, l_uds, l_lds, as28, las28, q;
  reg [15:0] ld;
  wire AC = halt ? ~host_cs : _as;
  wire ta = AC | q;
  wire T = ~l_as & cck & ((~vpa & ~(dbr & dbs)) | (vpa & vma & eclk[8])) & ~nrdy;
  wire EN = (~l_as & ~l_dt & ~cck & ~turbo) | (~las28 & l_dt & ~(dbr & xbs) & ~nrdy & turbo);
  always @(posedge clk) begin
    if (clk7_en) begin
      if (_as) begin halt <= cpu_halt; turbo <= cpu_speed; end
      lvpa <= vpa;
      if (eclk[9]) vma <= 1'b0; else if (eclk[3] & lvpa) vma <= 1'b1;
      lr_w <= halt ? ~host_we : r_w;
      l_as <= AC; l_dt <= ta;
      las28 <= as28;
    end
    l_uds <= halt ? ~host_bs[1] : _uds;
    l_lds <= halt ? ~host_bs[0] : _lds;
    as28 <= AC;
    if (~c1 & c3 & EN) ld <= data_in;
  end
  always @(posedge clk or posedge AC) begin
    if (AC) q <= 1'b1;
    else if (clk7n_en & T) q <= 1'b0;
  end
  assign rd = EN & lr_w;
  assign hwr = EN & ~lr_w & ~l_uds;
  assign lwr = EN & ~lr_w & ~l_lds;
  assign bls = dbs & ~l_as & l_dt;
  assign _dtack = ta;
  assign host_ack = ~ta;
  assign data = ld; assign host_rdat = ld;
  assign data_out = halt ? host_wdat : cpudatain;
  assign address_out = halt ? host_adr : address;
endmodule
