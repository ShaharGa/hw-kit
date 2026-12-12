module rtlpp_02345 (
  input clk,
  input [7:0] x_in,
  output reg [10:0] y_real,
  output reg [10:0] y_imag
);
  reg [7:0] x;
  wire [18:0] s = {{11{x[7]}}, x};
  wire [18:0] u = {11'd0, x};
  reg [18:0] c160, c200, c250, c231, c57, c111;
  reg [18:0] r0, r1, r2, r3, r4, r5;
  reg [18:0] m0, m1, m2, m3, m4, m5;
  reg [1:0] state;
  reg [4:0] count;
  reg [10:0] acc;
  reg [7:0] x0;

  always @(posedge clk) begin
    x <= x_in;
    c160 <= s * 19'd160;
    c200 <= s * 19'd200;
    c250 <= s * 19'd250;
    c231 <= s * 19'd231;
    c57  <= s * 19'd25 + u * 19'd32;
    c111 <= s * 19'd120 + u;
    r5 <= 19'd0 - c57;
    r4 <= r5 - c231;
    r3 <= r4 + c160;
    r2 <= r3 - c57;
    r1 <= r2 - c231;
    r0 <= r1 + c160;
    m5 <= c250;
    m4 <= m5 + c111;
    m3 <= m4 + c200;
    m2 <= m3 - c250;
    m1 <= m2 - c111;
    m0 <= m1 - c200;
  end

  always @(posedge clk) begin
    case (state)
      2'd0: begin
        x0 <= x_in;
        acc <= 11'd0;
        y_real <= 11'd0;
        y_imag <= 11'd0;
        count <= 5'd1;
        state <= 2'd1;
      end
      2'd1: begin
        if (count == 5'd8) state <= 2'd2;
        else acc <= acc + s[10:0];
        count <= count + 5'd1;
      end
      2'd2: begin
        if (count == 5'd15) begin
          y_real <= acc;
          y_imag <= 11'd0;
          state <= 2'd0;
        end else begin
          y_real <= r0[18:8] + {{3{x0[7]}}, x0};
          y_imag <= m0[18:8];
        end
        count <= count + 5'd1;
      end
      default: ;
    endcase
  end
endmodule
