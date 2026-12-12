module rtlpp_04539 (
  input  wire        clk,
  input  wire        rst,
  input  wire        flush_i,
  input  wire        adv_i,
  input  wire        start_i,
  input  wire        is_sub_i,
  input  wire        signa_i,
  input  wire [9:0]  exp10a_i,
  input  wire [23:0] fract24a_i,
  input  wire        infa_i,
  input  wire        signb_i,
  input  wire [9:0]  exp10b_i,
  input  wire [23:0] fract24b_i,
  input  wire        infb_i,
  input  wire        snan_i,
  input  wire        qnan_i,
  input  wire        anan_sign_i,
  input  wire        addsub_agtb_i,
  input  wire        addsub_aeqb_i,
  output reg         add_rdy_o,
  output reg         add_sign_o,
  output reg         add_sub_0_o,
  output reg         add_shr_o,
  output reg  [4:0]  add_shl_o,
  output reg  [9:0]  add_exp10sh0_o,
  output reg  [27:0] add_fract28_o,
  output reg         add_inv_o,
  output reg         add_inf_o,
  output reg         add_snan_o,
  output reg         add_qnan_o,
  output reg         add_anan_sign_o
);
  // ---------------- ready chain ----------------
  reg s1_rdy, s2_rdy;
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      s1_rdy <= 1'b0; s2_rdy <= 1'b0; add_rdy_o <= 1'b0;
    end else if (flush_i) begin
      s1_rdy <= 1'b0; s2_rdy <= 1'b0; add_rdy_o <= 1'b0;
    end else if (adv_i) begin
      s1_rdy <= start_i; s2_rdy <= s1_rdy; add_rdy_o <= s2_rdy;
    end
  end

  // ---------------- stage 1 ----------------
  wire        s1t_signb = signb_i ^ is_sub_i;
  wire        s1t_inv   = infa_i & infb_i & (signa_i ^ s1t_signb);
  wire        s1t_inf   = infa_i | infb_i;
  wire [23:0] s1t_fns   = addsub_agtb_i ? fract24a_i : fract24b_i;
  wire [23:0] s1t_fsh   = addsub_agtb_i ? fract24b_i : fract24a_i;
  wire [9:0]  s1t_diff  = addsub_agtb_i ? (exp10a_i - exp10b_i) : (exp10b_i - exp10a_i);
  wire        s1t_sign  = addsub_agtb_i ? signa_i : s1t_signb;
  wire [9:0]  s1t_exp   = addsub_agtb_i ? exp10a_i : exp10b_i;
  wire [4:0]  s1t_shr   = (|s1t_diff[9:5]) ? 5'd31 : s1t_diff[4:0];

  reg        s1_inv, s1_inf, s1_snan, s1_qnan, s1_anan_sign, s1_aeqb, s1_sign, s1_sub;
  reg [4:0]  s1_shr;
  reg [23:0] s1_fns, s1_fsh;
  reg [9:0]  s1_exp;
  always @(posedge clk) begin
    if (adv_i) begin
      s1_inv <= s1t_inv; s1_inf <= s1t_inf; s1_snan <= snan_i; s1_qnan <= qnan_i;
      s1_anan_sign <= anan_sign_i; s1_aeqb <= addsub_aeqb_i;
      s1_shr <= s1t_inf ? 5'd0 : s1t_shr;
      s1_fns <= s1t_inf ? 24'd0 : s1t_fns;
      s1_fsh <= s1t_inf ? 24'd0 : s1t_fsh;
      s1_sign <= s1t_sign; s1_exp <= s1t_exp;
      s1_sub <= signa_i ^ s1t_signb;
    end
  end

  // ---------------- stage 2 ----------------
  wire [25:0] s2t_shifted = {s1_fsh, 2'b00} >> s1_shr;
  wire [23:0] s2t_mask    = ~(24'hFFFFFF << (s1_shr - 5'd2));
  wire        s2t_sticky  = (s1_shr < 5'd3) ? 1'b0 : (|(s1_fsh & s2t_mask));
  wire [27:0] s2t_w1 = {1'b0, s2t_shifted, s2t_sticky};
  wire [27:0] s2t_w2 = {1'b0, s1_fns, 3'b000};
  wire [27:0] s2t_sum = s2t_w2 + (s1_sub ? ~s2t_w1 : s2t_w1) + {27'd0, s1_sub};

  reg        s2_inv, s2_inf, s2_snan, s2_qnan, s2_anan_sign, s2_sign, s2_sub0, s2_sticky;
  reg [9:0]  s2_exp;
  reg [26:0] s2_fract;
  always @(posedge clk) begin
    if (adv_i) begin
      s2_inv <= s1_inv; s2_inf <= s1_inf; s2_snan <= s1_snan; s2_qnan <= s1_qnan;
      s2_anan_sign <= s1_anan_sign; s2_sign <= s1_sign; s2_exp <= s1_exp;
      s2_fract <= s2t_sum[27:1];
      s2_sub0 <= s1_aeqb & s1_sub;
      s2_sticky <= s2t_sticky;
    end
  end

  // ---------------- stage 3 ----------------
  reg [4:0] nlz;
  integer i;
  always @* begin
    nlz = 5'd0;
    if (!(s2_fract[26] | s2_fract[25])) begin
      for (i = 0; i <= 24; i = i + 1)
        if (s2_fract[i]) nlz = 5'd25 - i[4:0];
    end
  end
  wire [4:0] e5m1 = s2_exp[4:0] - 5'd1;
  wire [4:0] shl =
      ((nlz == 5'd0) | s2_sub0 | (s2_exp == 10'd1)) ? 5'd0 :
      (s2_exp > {5'd0, nlz}) ? nlz :
      (s2_exp == {5'd0, nlz}) ? (nlz - 5'd1) : e5m1;

  always @(posedge clk) begin
    if (adv_i) begin
      add_inv_o <= s2_inv; add_inf_o <= s2_inf; add_snan_o <= s2_snan;
      add_qnan_o <= s2_qnan; add_anan_sign_o <= s2_anan_sign; add_sign_o <= s2_sign;
      add_sub_0_o <= s2_sub0;
      add_shr_o <= s2_fract[26];
      add_shl_o <= shl;
      add_exp10sh0_o <= s2_exp;
      add_fract28_o <= {s2_fract, s2_sticky};
    end
  end
endmodule
