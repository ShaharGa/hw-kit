module rtlpp_05399 (
  input  wire [3:0]  address,
  input  wire        chipselect,
  input  wire        clk,
  input  wire        reset_n,
  input  wire        write_n,
  input  wire [15:0] writedata,
  output wire        irq,
  output reg  [15:0] readdata
);
  reg [15:0] p0, p1, p2, p3;
  reg [63:0] counter, snapshot;
  reg [3:0]  control;
  reg running, force_reload, zero_d, timeout;
  wire wr = chipselect & ~write_n;
  wire [63:0] load_val = {p3, p2, p1, p0};
  wire zero = (counter == 64'd0);
  wire wr_period = wr & (address >= 4'd2) & (address <= 4'd5);
  wire start_s = wr & (address == 4'd1) & writedata[2];
  wire stop_s  = wr & (address == 4'd1) & writedata[3];
  wire timeout_ev = zero & ~zero_d;
  reg [15:0] rmux;
  always @(*) begin
    case (address)
      4'd0: rmux = {14'd0, running, timeout};
      4'd1: rmux = {12'd0, control};
      4'd2: rmux = p0;
      4'd3: rmux = p1;
      4'd4: rmux = p2;
      4'd5: rmux = p3;
      4'd6: rmux = snapshot[15:0];
      4'd7: rmux = snapshot[31:16];
      4'd8: rmux = snapshot[47:32];
      4'd9: rmux = snapshot[63:48];
      default: rmux = 16'd0;
    endcase
  end
  assign irq = timeout & control[0];
  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      p0 <= 16'hC34F; p1 <= 16'd0; p2 <= 16'd0; p3 <= 16'd0;
      counter <= 64'hC34F; snapshot <= 64'd0; control <= 4'd0;
      running <= 1'b0; force_reload <= 1'b0; zero_d <= 1'b0; timeout <= 1'b0;
      readdata <= 16'd0;
    end else begin
      if (wr && address == 4'd2) p0 <= writedata;
      if (wr && address == 4'd3) p1 <= writedata;
      if (wr && address == 4'd4) p2 <= writedata;
      if (wr && address == 4'd5) p3 <= writedata;
      if (wr && address >= 4'd6 && address <= 4'd9) snapshot <= counter;
      if (wr && address == 4'd1) control <= writedata[3:0];
      force_reload <= wr_period;
      if (running || force_reload) begin
        if (zero || force_reload) counter <= load_val;
        else counter <= counter - 64'd1;
      end
      if (start_s) running <= 1'b1;
      else if (stop_s || force_reload || (zero && !control[1])) running <= 1'b0;
      zero_d <= zero;
      if (wr && address == 4'd0) timeout <= 1'b0;
      else if (timeout_ev) timeout <= 1'b1;
      readdata <= rmux;
    end
  end
endmodule
