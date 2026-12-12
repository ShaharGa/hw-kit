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
  input  wire                  clk,
  input  wire                  rst,
  input  wire [DATA_WIDTH-1:0] s_axis_tdata,
  input  wire [KEEP_WIDTH-1:0] s_axis_tkeep,
  input  wire                  s_axis_tvalid,
  output wire                  s_axis_tready,
  input  wire                  s_axis_tlast,
  input  wire [ID_WIDTH-1:0]   s_axis_tid,
  input  wire [DEST_WIDTH-1:0] s_axis_tdest,
  input  wire [USER_WIDTH-1:0] s_axis_tuser,
  output wire [DATA_WIDTH-1:0] m_axis_tdata,
  output wire [KEEP_WIDTH-1:0] m_axis_tkeep,
  output wire                  m_axis_tvalid,
  input  wire                  m_axis_tready,
  output wire                  m_axis_tlast,
  output wire [ID_WIDTH-1:0]   m_axis_tid,
  output wire [DEST_WIDTH-1:0] m_axis_tdest,
  output wire [USER_WIDTH-1:0] m_axis_tuser
);
  localparam FIFO_ADDR_WIDTH = 4;

  reg [DATA_WIDTH-1:0] d0 = 0, d1 = 0;
  reg [KEEP_WIDTH-1:0] k0 = 0, k1 = 0;
  reg v0 = 0, v1 = 0;
  reg l0 = 0, l1 = 0;
  reg [ID_WIDTH-1:0] i0 = 0, i1 = 0;
  reg [DEST_WIDTH-1:0] de0 = 0, de1 = 0;
  reg [USER_WIDTH-1:0] u0 = 0, u1 = 0;
  reg r0 = 0, r1 = 0;

  reg [DATA_WIDTH-1:0] mem_d [0:15];
  reg [KEEP_WIDTH-1:0] mem_k [0:15];
  reg                  mem_l [0:15];
  reg [ID_WIDTH-1:0]   mem_i [0:15];
  reg [DEST_WIDTH-1:0] mem_de [0:15];
  reg [USER_WIDTH-1:0] mem_u [0:15];

  reg [4:0] wr_ptr = 0, rd_ptr = 0;
  reg half_full = 0;
  reg [DATA_WIDTH-1:0] o_d = 0;
  reg [KEEP_WIDTH-1:0] o_k = 0;
  reg o_v = 0;
  reg o_l = 0;
  reg [ID_WIDTH-1:0] o_i = 0;
  reg [DEST_WIDTH-1:0] o_de = 0;
  reg [USER_WIDTH-1:0] o_u = 0;

  wire empty = (wr_ptr == rd_ptr);
  wire full = (wr_ptr == {~rd_ptr[4], rd_ptr[3:0]});
  wire [4:0] diff = wr_ptr - rd_ptr;

  assign s_axis_tready = r0;

  always @(posedge clk) begin
    d0 <= s_axis_tdata; k0 <= s_axis_tkeep; l0 <= s_axis_tlast;
    i0 <= s_axis_tid; de0 <= s_axis_tdest; u0 <= s_axis_tuser;
    v0 <= s_axis_tvalid & s_axis_tready;
    d1 <= d0; k1 <= k0; l1 <= l0; i1 <= i0; de1 <= de0; u1 <= u0;
    v1 <= v0;
    r1 <= ~half_full;
    r0 <= r1;
    if (rst) begin
      v0 <= 1'b0; v1 <= 1'b0; r0 <= 1'b0; r1 <= 1'b0;
    end
  end

  always @(posedge clk) begin
    half_full <= (diff >= 5'd8);
    if (!full && v1) begin
      mem_d[wr_ptr[3:0]] <= d1;
      mem_k[wr_ptr[3:0]] <= k1;
      mem_l[wr_ptr[3:0]] <= l1;
      mem_i[wr_ptr[3:0]] <= i1;
      mem_de[wr_ptr[3:0]] <= de1;
      mem_u[wr_ptr[3:0]] <= u1;
      wr_ptr <= wr_ptr + 5'd1;
    end
    o_v <= o_v & ~m_axis_tready;
    if (!empty && (!o_v || m_axis_tready)) begin
      o_d <= mem_d[rd_ptr[3:0]];
      o_k <= mem_k[rd_ptr[3:0]];
      o_l <= mem_l[rd_ptr[3:0]];
      o_i <= mem_i[rd_ptr[3:0]];
      o_de <= mem_de[rd_ptr[3:0]];
      o_u <= mem_u[rd_ptr[3:0]];
      o_v <= 1'b1;
      rd_ptr <= rd_ptr + 5'd1;
    end
    if (rst) begin
      wr_ptr <= 5'd0; rd_ptr <= 5'd0; o_v <= 1'b0;
    end
  end

  assign m_axis_tdata = o_d;
  assign m_axis_tkeep = {KEEP_WIDTH{1'b1}};
  assign m_axis_tvalid = o_v;
  assign m_axis_tlast = o_l;
  assign m_axis_tid = {ID_WIDTH{1'b0}};
  assign m_axis_tdest = {DEST_WIDTH{1'b0}};
  assign m_axis_tuser = o_u;
endmodule
