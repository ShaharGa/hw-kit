module rtlpp_00534 (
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
  output reg  [4:0]  add_shl_o,
  output reg  [9:0]  add_exp10shl_o,
  output reg  [9:0]  add_exp10sh0_o,
  output reg  [27:0] add_fract28_o,
  output reg         add_inv_o,
  output reg         add_inf_o,
  output reg         add_snan_o,
  output reg         add_qnan_o,
  output reg         add_anan_sign_o
);
  // stage 1
  wire bs = signb_i ^ is_sub_i;
  wire inf = infa_i | infb_i;
  wire [23:0] nsh_c = addsub_agtb_i ? fract24a_i : fract24b_i;
  wire [23:0] fsh_c = addsub_agtb_i ? fract24b_i : fract24a_i;
  wire [9:0]  exp_c = addsub_agtb_i ? exp10a_i : exp10b_i;
  wire [9:0]  dif_c = addsub_agtb_i ? (exp10a_i - exp10b_i) : (exp10b_i - exp10a_i);
  wire        sgn_c = addsub_agtb_i ? signa_i : bs;
  wire [4:0]  sh_c  = (|dif_c[9:5]) ? 5'd31 : dif_c[4:0];

  reg inv1, inf1, snan1, qnan1, anan1, aeqb1, sign1, sub1;
  reg [4:0] shr1;
  reg [9:0] exp1;
  reg [23:0] nsh1, fsh1;
  reg rdy1, rdy2;

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      rdy1 <= 1'b0; rdy2 <= 1'b0; add_rdy_o <= 1'b0;
    end else if (flush_i) begin
      rdy1 <= 1'b0; rdy2 <= 1'b0; add_rdy_o <= 1'b0;
    end else if (adv_i) begin
      rdy1 <= start_i; rdy2 <= rdy1; add_rdy_o <= rdy2;
    end
  end

  always @(posedge clk) begin
    if (adv_i) begin
      inv1 <= infa_i & infb_i & (signa_i ^ bs);
      inf1 <= inf;
      snan1 <= snan_i; qnan1 <= qnan_i; anan1 <= anan_sign_i; aeqb1 <= addsub_aeqb_i;
      shr1 <= inf ? 5'd0 : sh_c;
      sign1 <= sgn_c;
      sub1 <= signa_i ^ bs;
      exp1 <= exp_c;
      nsh1 <= inf ? 24'd0 : nsh_c;
      fsh1 <= inf ? 24'd0 : fsh_c;
    end
  end

  // stage 2
  wire [25:0] shifted = {fsh1, 2'b00} >> shr1;
  wire [4:0]  shm2 = shr1 - 5'd2;
  wire [31:0] mask = (32'd1 << shm2) - 32'd1;
  wire sticky = (shr1 < 5'd3) ? 1'b0 : (|(fsh1 & mask[23:0]));
  wire [27:0] X = {1'b0, shifted, sticky};
  wire [27:0] S = {1'b0, nsh1, 3'b000} + (sub1 ? ~X : X) + {27'd0, sub1};

  reg inv2, inf2, snan2, qnan2, anan2, sign2, sub0, sticky2;
  reg [9:0] exp2;
  reg [26:0] fr2;

  always @(posedge clk) begin
    if (adv_i) begin
      inv2 <= inv1; inf2 <= inf1; snan2 <= snan1; qnan2 <= qnan1; anan2 <= anan1;
      sign2 <= sign1; exp2 <= exp1; fr2 <= S[27:1];
      sub0 <= aeqb1 & sub1; sticky2 <= sticky;
    end
  end

  // stage 3
  reg [4:0] z;
  integer i;
  always @(*) begin
    z = 5'd0;
    if (!(fr2 == 27'd0 || fr2[26] || fr2[25])) begin
      for (i = 0; i <= 24; i = i + 1)
        if (fr2[i]) z = 25 - i;
    end
  end
  reg [4:0] shl;
  reg [9:0] eshl;
  always @(*) begin
    if (z == 5'd0 || exp2 == 10'd1) begin
      shl = 5'd0; eshl = exp2;
    end else if (exp2 > {5'd0, z}) begin
      shl = z; eshl = exp2 - {5'd0, z};
    end else if (exp2 == {5'd0, z}) begin
      shl = z - 5'd1; eshl = 10'd1;
    end else begin
      shl = exp2[4:0] - 5'd1; eshl = 10'd1;
    end
  end

  always @(posedge clk) begin
    if (adv_i) begin
      add_inv_o <= inv2; add_inf_o <= inf2; add_snan_o <= snan2; add_qnan_o <= qnan2;
      add_anan_sign_o <= anan2; add_sign_o <= sign2; add_sub_0_o <= sub0;
      add_shl_o <= shl; add_exp10shl_o <= eshl; add_exp10sh0_o <= exp2;
      add_fract28_o <= {fr2, sticky2};
    end
  end
endmodule
