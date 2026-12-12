module rtlpp_04539 (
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
  output reg        add_shr_o,
  output reg [4:0]  add_shl_o,
  output reg [9:0]  add_exp10sh0_o,
  output reg [27:0] add_fract28_o,
  output reg        add_inv_o,
  output reg        add_inf_o,
  output reg        add_snan_o,
  output reg        add_qnan_o,
  output reg        add_anan_sign_o
);
  // ready chain
  reg s1_ready, s2_ready;
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      s1_ready <= 1'b0; s2_ready <= 1'b0; add_rdy_o <= 1'b0;
    end else if (flush_i) begin
      s1_ready <= 1'b0; s2_ready <= 1'b0; add_rdy_o <= 1'b0;
    end else if (adv_i) begin
      s1_ready <= start_i; s2_ready <= s1_ready; add_rdy_o <= s2_ready;
    end
  end

  // stage 1
  reg        s1_inv, s1_inf, s1_snan, s1_qnan, s1_anan, s1_aeqb, s1_sign, s1_sub;
  reg [4:0]  s1_shr;
  reg [9:0]  s1_exp;
  reg [23:0] s1_nsh, s1_fsh;

  wire g = addsub_agtb_i;
  wire inf_w = infa_i | infb_i;
  wire sb = signb_i ^ is_sub_i;
  wire [9:0] d = g ? (exp10a_i - exp10b_i) : (exp10b_i - exp10a_i);
  wire [4:0] shr_w = d[4:0] | {5{|d[9:5]}};

  always @(posedge clk) begin
    if (adv_i) begin
      s1_inv  <= infa_i & infb_i & (signa_i ^ sb);
      s1_inf  <= inf_w;
      s1_snan <= snan_i;
      s1_qnan <= qnan_i;
      s1_anan <= anan_sign_i;
      s1_aeqb <= addsub_aeqb_i;
      s1_shr  <= inf_w ? 5'd0 : shr_w;
      s1_sign <= g ? signa_i : sb;
      s1_sub  <= signa_i ^ sb;
      s1_exp  <= g ? exp10a_i : exp10b_i;
      s1_nsh  <= inf_w ? 24'd0 : (g ? fract24a_i : fract24b_i);
      s1_fsh  <= inf_w ? 24'd0 : (g ? fract24b_i : fract24a_i);
    end
  end

  // stage 2
  reg        s2_inv, s2_inf, s2_snan, s2_qnan, s2_anan, s2_sign, s2_sub0, s2_sticky;
  reg [9:0]  s2_exp;
  reg [26:0] s2_fract27;

  reg sticky_w;
  integer j;
  always @* begin
    sticky_w = 1'b0;
    for (j = 0; j < 24; j = j + 1)
      if ((j + 3) <= s1_shr && s1_fsh[j]) sticky_w = 1'b1;
  end
  wire [25:0] fsh26 = {s1_fsh, 2'b00};
  wire [25:0] shifted = fsh26 >> s1_shr;
  wire [27:0] shr28 = {1'b0, shifted, sticky_w};
  wire [27:0] addv = {1'b0, s1_nsh, 3'b000} + (shr28 ^ {28{s1_sub}}) + {27'd0, s1_sub};

  always @(posedge clk) begin
    if (adv_i) begin
      s2_inv <= s1_inv; s2_inf <= s1_inf; s2_snan <= s1_snan; s2_qnan <= s1_qnan;
      s2_anan <= s1_anan; s2_sign <= s1_sign; s2_exp <= s1_exp;
      s2_fract27 <= addv[27:1];
      s2_sub0 <= s1_aeqb & s1_sub;
      s2_sticky <= sticky_w;
    end
  end

  // stage 3
  reg [4:0] nlz;
  integer m;
  always @* begin
    nlz = 5'd0;
    for (m = 0; m <= 25; m = m + 1)
      if (s2_fract27[m]) nlz = 25 - m;
    if (s2_fract27[26]) nlz = 5'd0;
  end
  reg [4:0] shl_w;
  always @* begin
    if (nlz == 5'd0 || s2_sub0 || s2_exp == 10'd1) shl_w = 5'd0;
    else if (s2_exp > {5'd0, nlz}) shl_w = nlz;
    else if (s2_exp == {5'd0, nlz}) shl_w = nlz - 5'd1;
    else shl_w = s2_exp[4:0] - 5'd1;
  end

  always @(posedge clk) begin
    if (adv_i) begin
      add_inv_o <= s2_inv; add_inf_o <= s2_inf; add_snan_o <= s2_snan;
      add_qnan_o <= s2_qnan; add_anan_sign_o <= s2_anan; add_sign_o <= s2_sign;
      add_sub_0_o <= s2_sub0;
      add_shr_o <= s2_fract27[26];
      add_shl_o <= shl_w;
      add_exp10sh0_o <= s2_exp;
      add_fract28_o <= {s2_fract27, s2_sticky};
    end
  end
endmodule
