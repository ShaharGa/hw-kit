module origen_132111 (
  input mem_clk,
  input hreset_n,
  input crt_req,
  input cpu_rd_req,
  input cpu_wr_req,
  input a_empty,
  input b_empty,
  input a_full_done,
  input b_full_done,
  input sync_crt_line_end,
  output crt_gnt,
  output cpu_wr_gnt,
  output cpu_rd_gnt
);
  reg [2:0] st, nx;
  always @(*) begin
    case (st)
      3'b000: nx = crt_req ? 3'b010 : cpu_wr_req ? 3'b011 : cpu_rd_req ? 3'b100 : 3'b000;
      3'b010: nx = a_empty ? 3'b101 : b_empty ? 3'b110 : 3'b010;
      3'b011: nx = cpu_wr_req ? 3'b011 : 3'b000;
      3'b100: nx = cpu_rd_req ? 3'b100 : 3'b000;
      3'b101: nx = a_full_done ? 3'b000 : 3'b101;
      3'b110: nx = b_full_done ? 3'b000 : 3'b110;
      default: nx = 3'b000;
    endcase
    if (sync_crt_line_end) nx = 3'b000;
  end
  always @(posedge mem_clk or negedge hreset_n) begin
    if (!hreset_n) st <= 3'b000;
    else st <= nx;
  end
  assign crt_gnt = (st == 3'b101) | (st == 3'b110);
  assign cpu_wr_gnt = (st == 3'b011);
  assign cpu_rd_gnt = (st == 3'b100);
endmodule
