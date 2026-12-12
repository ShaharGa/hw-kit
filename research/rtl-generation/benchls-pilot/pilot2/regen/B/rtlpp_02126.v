module rtlpp_02126 (
  input             clk,
  input             reset_n,
  input      [4:0]  upstream_address,
  input      [3:0]  upstream_burstcount,
  input      [1:0]  upstream_byteenable,
  input             upstream_debugaccess,
  input      [3:0]  upstream_nativeaddress,
  input             upstream_read,
  input             upstream_write,
  input      [15:0] upstream_writedata,
  input      [15:0] downstream_readdata,
  input             downstream_readdatavalid,
  input             downstream_waitrequest,
  output reg [3:0]  reg_downstream_address,
  output reg [4:0]  reg_downstream_arbitrationshare,
  output reg        reg_downstream_burstcount,
  output reg [1:0]  reg_downstream_byteenable,
  output reg        reg_downstream_debugaccess,
  output reg [3:0]  reg_downstream_nativeaddress,
  output reg        reg_downstream_read,
  output reg        reg_downstream_write,
  output reg [15:0] reg_downstream_writedata,
  output reg [15:0] upstream_readdata,
  output reg        upstream_readdatavalid,
  output            upstream_waitrequest
);
  reg [4:0] RA;
  reg [2:0] T;
  wire busy = (T != 3'd0);
  wire dw = downstream_waitrequest;
  assign upstream_waitrequest = dw | busy;
  wire [4:0] cur_addr = busy ? RA : upstream_address;
  wire ds_read  = upstream_read | busy;
  wire ds_write = upstream_write & ~ds_read;
  wire [3:0] bcm1 = upstream_burstcount - 4'd1;

  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      RA <= 5'd0;
      T <= 3'd0;
      upstream_readdatavalid <= 1'b0;
      upstream_readdata <= 16'd0;
      reg_downstream_address <= 4'd0;
      reg_downstream_arbitrationshare <= 5'd0;
      reg_downstream_burstcount <= 1'b0;
      reg_downstream_byteenable <= 2'd0;
      reg_downstream_debugaccess <= 1'b0;
      reg_downstream_nativeaddress <= 4'd0;
      reg_downstream_read <= 1'b0;
      reg_downstream_write <= 1'b0;
      reg_downstream_writedata <= 16'd0;
    end else begin
      if (!busy) RA <= upstream_address;
      if (upstream_read & ~upstream_waitrequest) T <= bcm1[2:0];
      else if (ds_read & ~dw & busy) T <= T - 3'd1;
      upstream_readdatavalid <= downstream_readdatavalid;
      upstream_readdata <= downstream_readdata;
      if (!dw) begin
        reg_downstream_address <= cur_addr[3:0];
        reg_downstream_arbitrationshare <= {1'b0, upstream_burstcount};
        reg_downstream_burstcount <= 1'b1;
        reg_downstream_byteenable <= upstream_byteenable;
        reg_downstream_debugaccess <= upstream_debugaccess;
        reg_downstream_nativeaddress <= upstream_nativeaddress;
        reg_downstream_read <= ds_read;
        reg_downstream_write <= ds_write;
        reg_downstream_writedata <= upstream_writedata;
      end
    end
  end
endmodule
