module axis_pipeline_fifo #(
  parameter DATA_WIDTH = 8,
  parameter KEEP_ENABLE = 0,
  parameter KEEP_WIDTH = 1,
  parameter LAST_ENABLE = 1,
  parameter ID_ENABLE = 0,
  parameter ID_WIDTH = 8,
  parameter DEST_ENABLE = 0,
  parameter DEST_WIDTH = 8,
  parameter USER_ENABLE = 1,
  parameter USER_WIDTH = 1,
  parameter LENGTH = 2
) (
  input        clk,
  input        rst,
  input  [7:0] s_axis_tdata,
  input  [0:0] s_axis_tkeep,
  input        s_axis_tvalid,
  output       s_axis_tready,
  input        s_axis_tlast,
  input  [7:0] s_axis_tid,
  input  [7:0] s_axis_tdest,
  input  [0:0] s_axis_tuser,
  output [7:0] m_axis_tdata,
  output [0:0] m_axis_tkeep,
  output       m_axis_tvalid,
  input        m_axis_tready,
  output       m_axis_tlast,
  output [7:0] m_axis_tid,
  output [7:0] m_axis_tdest,
  output [0:0] m_axis_tuser
);
  reg v0 = 1'b0, v1 = 1'b0;
  reg [9:0] b0 = 10'd0, b1 = 10'd0;
  reg r0 = 1'b0, r1 = 1'b0, hf = 1'b0;
  reg [9:0] mem [0:15];
  reg [4:0] wp = 5'd0, rp = 5'd0;
  reg ov = 1'b0;
  reg [9:0] ob = 10'd0;

  wire full  = (wp == (rp ^ 5'd16));
  wire empty = (wp == rp);
  wire [4:0] diff = wp - rp;
  wire rd = ~empty & (~ov | m_axis_tready);

  assign s_axis_tready = r0;
  assign m_axis_tdata  = ob[9:2];
  assign m_axis_tlast  = ob[1];
  assign m_axis_tuser  = ob[0];
  assign m_axis_tvalid = ov;
  assign m_axis_tkeep  = 1'b1;
  assign m_axis_tid    = 8'd0;
  assign m_axis_tdest  = 8'd0;

  always @(posedge clk) begin
    hf <= (diff >= 5'd8);
    if (~full & v1) begin
      mem[wp[3:0]] <= b1;
      wp <= wp + 5'd1;
    end
    if (rd) begin
      ob <= mem[rp[3:0]];
      rp <= rp + 5'd1;
      ov <= 1'b1;
    end else begin
      ov <= ov & ~m_axis_tready;
    end
    v0 <= s_axis_tvalid & r0;
    v1 <= v0;
    b0 <= {s_axis_tdata, s_axis_tlast, s_axis_tuser[0]};
    b1 <= b0;
    r1 <= ~hf;
    r0 <= r1;
    if (rst) begin
      v0 <= 1'b0; v1 <= 1'b0; r0 <= 1'b0; r1 <= 1'b0;
      wp <= 5'd0; rp <= 5'd0; ov <= 1'b0;
    end
  end
endmodule
