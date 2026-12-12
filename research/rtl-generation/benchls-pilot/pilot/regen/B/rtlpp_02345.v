module rtlpp_02345 (
  input clk,
  input [7:0] x_in,
  output reg [10:0] y_real,
  output reg [10:0] y_imag
);
  reg [7:0] x;
  reg [18:0] c160, c200, c250, c57, c111, c231;
  reg [18:0] r0, r1, r2, r3, r4, r5;
  reg [18:0] i0, i1, i2, i3, i4, i5;
  reg [1:0] st;
  reg [4:0] cnt;
  reg [10:0] accu;
  reg [7:0] x0;

  wire [18:0] s = {{11{x[7]}}, x};
  wire [18:0] u = {11'd0, x};
  wire [10:0] sx0 = {{3{x0[7]}}, x0};

  always @(posedge clk) begin
    x <= x_in;
    c160 <= s * 19'd160;
    c200 <= s * 19'd200;
    c250 <= s * 19'd250;
    c57  <= s * 19'd25 + u * 19'd32;
    c111 <= s * 19'd120 + u;
    c231 <= s * 19'd231;
    r0 <= r1 + c160;
    r1 <= r2 - c231;
    r2 <= r3 - c57;
    r3 <= r4 + c160;
    r4 <= r5 - c231;
    r5 <= 19'd0 - c57;
    i0 <= i1 - c200;
    i1 <= i2 - c111;
    i2 <= i3 - c250;
    i3 <= i4 + c200;
    i4 <= i5 + c111;
    i5 <= c250;
    case (st)
      2'd0: begin
        st <= 2'd1;
        cnt <= 5'd1;
        x0 <= x_in;
        accu <= 11'd0;
        y_real <= 11'd0;
        y_imag <= 11'd0;
      end
      2'd1: begin
        if (cnt == 5'd8) st <= 2'd2;
        else accu <= accu + s[10:0];
        cnt <= cnt + 5'd1;
      end
      2'd2: begin
        if (cnt == 5'd15) begin
          y_real <= accu;
          y_imag <= 11'd0;
          st <= 2'd0;
        end else begin
          y_real <= r0[18:8] + sx0;
          y_imag <= i0[18:8];
        end
        cnt <= cnt + 5'd1;
      end
      default: ;
    endcase
  end
endmodule
