module mg_07329 (
  input clk, input clk7_en, input clk7n_en, input blk, input c1, input c3, input vpa, input dbr, input dbs,
  input xbs, input nrdy, output bls, input cck, input [3:0] memory_config, input [9:0] eclk,
  input cpu_speed, output reg turbo, input _as, input _lds, input _uds, input r_w, output _dtack,
  output rd, output hwr, output lwr, input [23:1] address, output [23:1] address_out,
  output [15:0] data, input [15:0] cpudatain, output [15:0] data_out, input [15:0] data_in,
  input _cpu_reset, input cpu_halt, input host_cs, input [23:1] host_adr, input host_we,
  input [1:0] host_bs, input [15:0] host_wdat, output [15:0] host_rdat, output host_ack
);
  reg halt = 1'b0;
  reg lvpa, vma, lr_w, l_as, l_dtack, l_as28m, as28, l_uds, l_lds, ta_n;
  reg [15:0] ldata_in;
  wire S = halt ? ~host_cs : _as;
  always @(posedge clk) begin
    if (clk7_en && _as) begin halt <= cpu_halt; turbo <= cpu_speed; end
    if (clk7_en) begin
      lvpa <= vpa;
      if (eclk[9]) vma <= 1'b0; else if (eclk[3] && lvpa) vma <= 1'b1;
      lr_w <= halt ? ~host_we : r_w;
      l_as <= S;
      l_dtack <= _dtack;
      l_as28m <= as28;
    end
    as28 <= S;
    l_uds <= halt ? ~host_bs[1] : _uds;
    l_lds <= halt ? ~host_bs[0] : _lds;
  end
  always @(posedge clk or posedge S) begin
    if (S) ta_n <= 1'b1;
    else if (clk7n_en) begin
      if (!l_as && cck && !nrdy && ((!vpa && !(dbr && dbs)) || (vpa && vma && eclk[8]))) ta_n <= 1'b0;
    end
  end
  assign _dtack = ta_n;
  assign host_ack = ~ta_n;
  wire enable = (!l_as && !l_dtack && !cck && !turbo) || (!l_as28m && l_dtack && !(dbr && xbs) && !nrdy && turbo);
  assign rd = enable & lr_w;
  assign hwr = enable & ~lr_w & ~l_uds;
  assign lwr = enable & ~lr_w & ~l_lds;
  assign bls = dbs & ~l_as & l_dtack;
  always @(posedge clk) if (!c1 && c3 && enable) ldata_in <= data_in;
  assign data = ldata_in; assign host_rdat = ldata_in;
  assign data_out = halt ? host_wdat : cpudatain;
  assign address_out = halt ? host_adr : address;
endmodule
