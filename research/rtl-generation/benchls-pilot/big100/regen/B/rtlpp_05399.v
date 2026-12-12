module rtlpp_05399 (
  input             clk,
  input             reset_n,
  input      [3:0]  address,
  input             chipselect,
  input             write_n,
  input      [15:0] writedata,
  output reg [15:0] readdata,
  output            irq
);
  reg [63:0] cnt;
  reg        fr, run, dz, to;
  reg [15:0] p0, p1, p2, p3;
  reg [63:0] snap;
  reg [3:0]  ctl;

  wire wen = chipselect & ~write_n;
  wire wr0 = wen & (address == 4'd0);
  wire wr1 = wen & (address == 4'd1);
  wire wr2 = wen & (address == 4'd2);
  wire wr3 = wen & (address == 4'd3);
  wire wr4 = wen & (address == 4'd4);
  wire wr5 = wen & (address == 4'd5);
  wire wrs = wen & (address >= 4'd6) & (address <= 4'd9);
  wire start = wr1 & writedata[2];
  wire stop  = wr1 & writedata[3];
  wire z = (cnt == 64'd0);
  wire [63:0] lv = {p3, p2, p1, p0};

  assign irq = to & ctl[0];

  reg [15:0] m;
  always @* begin
    case (address)
      4'd0: m = {14'b0, run, to};
      4'd1: m = {12'b0, ctl};
      4'd2: m = p0;
      4'd3: m = p1;
      4'd4: m = p2;
      4'd5: m = p3;
      4'd6: m = snap[15:0];
      4'd7: m = snap[31:16];
      4'd8: m = snap[47:32];
      4'd9: m = snap[63:48];
      default: m = 16'd0;
    endcase
  end

  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      cnt <= 64'hC34F; fr <= 1'b0; run <= 1'b0; dz <= 1'b0; to <= 1'b0;
      readdata <= 16'd0; p0 <= 16'hC34F; p1 <= 16'd0; p2 <= 16'd0; p3 <= 16'd0;
      snap <= 64'd0; ctl <= 4'd0;
    end else begin
      readdata <= m;
      if (run | fr) cnt <= (z | fr) ? lv : cnt - 64'd1;
      if (start) run <= 1'b1;
      else if (stop | fr | (z & ~ctl[1])) run <= 1'b0;
      if (wr0) to <= 1'b0;
      else if (z & ~dz) to <= 1'b1;
      dz <= z;
      if (wrs) snap <= cnt;
      fr <= wr2 | wr3 | wr4 | wr5;
      if (wr2) p0 <= writedata;
      if (wr3) p1 <= writedata;
      if (wr4) p2 <= writedata;
      if (wr5) p3 <= writedata;
      if (wr1) ctl <= writedata[3:0];
    end
  end
endmodule
