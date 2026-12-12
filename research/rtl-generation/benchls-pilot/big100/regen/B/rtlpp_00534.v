module rtlpp_00534 (
  input             clk,
  input             rst,
  input             flush_i,
  input             adv_i,
  input             start_i,
  input             is_sub_i,
  input             signa_i,
  input             signb_i,
  input      [9:0]  exp10a_i,
  input      [9:0]  exp10b_i,
  input      [23:0] fract24a_i,
  input      [23:0] fract24b_i,
  input             infa_i,
  input             infb_i,
  input             snan_i,
  input             qnan_i,
  input             anan_sign_i,
  input             addsub_agtb_i,
  input             addsub_aeqb_i,
  output reg        add_rdy_o,
  output reg        add_sign_o,
  output reg        add_sub_0_o,
  output reg        add_inv_o,
  output reg        add_inf_o,
  output reg        add_snan_o,
  output reg        add_qnan_o,
  output reg        add_anan_sign_o,
  output reg [4:0]  add_shl_o,
  output reg [9:0]  add_exp10shl_o,
  output reg [9:0]  add_exp10sh0_o,
  output reg [27:0] add_fract28_o
);
  reg r1, r2;
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      r1 <= 1'b0; r2 <= 1'b0; add_rdy_o <= 1'b0;
    end else if (flush_i) begin
      r1 <= 1'b0; r2 <= 1'b0; add_rdy_o <= 1'b0;
    end else if (adv_i) begin
      r1 <= start_i; r2 <= r1; add_rdy_o <= r2;
    end
  end

  // stage 1
  wire g = addsub_agtb_i;
  wire sb = signb_i ^ is_sub_i;
  wire inf_c = infa_i | infb_i;
  wire [9:0] d = g ? (exp10a_i - exp10b_i) : (exp10b_i - exp10a_i);
  wire [4:0] shr_c = inf_c ? 5'd0 : ((d[9:5] != 5'd0) ? 5'd31 : d[4:0]);
  reg s1_inv, s1_inf, s1_snan, s1_qnan, s1_anan, s1_aeqb, s1_sgn, s1_sub;
  reg [4:0] s1_shr;
  reg [9:0] s1_exp;
  reg [23:0] s1_nsh, s1_fsh;

  // stage 2
  wire [31:0] one_sh = 32'd1 << (s1_shr - 5'd2);
  wire [23:0] mask = (s1_shr <= 5'd2) ? 24'd0 : (one_sh[23:0] - 24'd1);
  wire st_c = |(s1_fsh & mask);
  wire [25:0] fsh2 = {s1_fsh, 2'b00};
  wire [25:0] sh26 = fsh2 >> s1_shr;
  wire [27:0] x = {1'b0, sh26, st_c};
  wire [27:0] sum = {1'b0, s1_nsh, 3'b000} + (x ^ (s1_sub ? 28'hFFFFFFF : 28'h0)) + {27'd0, s1_sub};
  reg s2_inv, s2_inf, s2_snan, s2_qnan, s2_anan, s2_sign, s2_sub0, s2_stk;
  reg [9:0] s2_exp;
  reg [26:0] s2_f27;

  // stage 3
  reg [4:0] nlz;
  reg [4:0] shl_c;
  reg [9:0] ex_c;
  integer k;
  always @* begin
    nlz = 5'd0;
    if (!(s2_f27[26] | s2_f27[25] | (s2_f27 == 27'd0))) begin
      for (k = 0; k <= 24; k = k + 1)
        if (s2_f27[k]) nlz = 5'd25 - k[4:0];
    end
    if (nlz == 5'd0 || s2_exp == 10'd1) begin
      shl_c = 5'd0; ex_c = s2_exp;
    end else if (s2_exp > {5'd0, nlz}) begin
      shl_c = nlz; ex_c = s2_exp - {5'd0, nlz};
    end else if (s2_exp == {5'd0, nlz}) begin
      shl_c = nlz - 5'd1; ex_c = 10'd1;
    end else begin
      shl_c = s2_exp[4:0] - 5'd1; ex_c = 10'd1;
    end
  end

  always @(posedge clk) begin
    if (adv_i) begin
      s1_inv <= infa_i & infb_i & (signa_i ^ sb);
      s1_inf <= inf_c; s1_snan <= snan_i; s1_qnan <= qnan_i; s1_anan <= anan_sign_i;
      s1_aeqb <= addsub_aeqb_i;
      s1_shr <= shr_c;
      s1_sgn <= g ? signa_i : sb;
      s1_sub <= signa_i ^ sb;
      s1_exp <= g ? exp10a_i : exp10b_i;
      s1_nsh <= inf_c ? 24'd0 : (g ? fract24a_i : fract24b_i);
      s1_fsh <= inf_c ? 24'd0 : (g ? fract24b_i : fract24a_i);

      s2_inv <= s1_inv; s2_inf <= s1_inf; s2_snan <= s1_snan; s2_qnan <= s1_qnan;
      s2_anan <= s1_anan; s2_sign <= s1_sgn; s2_exp <= s1_exp; s2_f27 <= sum[27:1];
      s2_sub0 <= s1_aeqb & s1_sub; s2_stk <= st_c;

      add_inv_o <= s2_inv; add_inf_o <= s2_inf; add_snan_o <= s2_snan; add_qnan_o <= s2_qnan;
      add_anan_sign_o <= s2_anan; add_sign_o <= s2_sign; add_sub_0_o <= s2_sub0;
      add_shl_o <= shl_c; add_exp10shl_o <= ex_c; add_exp10sh0_o <= s2_exp;
      add_fract28_o <= {s2_f27, s2_stk};
    end
  end
endmodule
