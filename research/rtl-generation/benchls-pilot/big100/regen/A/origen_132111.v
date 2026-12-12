module origen_132111(mem_clk, hreset_n, crt_req, cpu_rd_req, cpu_wr_req, a_empty, b_empty, a_full_done, b_full_done, sync_crt_line_end, crt_gnt, cpu_wr_gnt, cpu_rd_gnt);
input mem_clk, hreset_n, crt_req, cpu_rd_req, cpu_wr_req, a_empty, b_empty, a_full_done, b_full_done, sync_crt_line_end;
output crt_gnt, cpu_wr_gnt, cpu_rd_gnt;
localparam IDLE = 3'd0, CRT = 3'd2, WR = 3'd3, RD = 3'd4, A = 3'd5, B = 3'd6;
reg [2:0] state, nstate;
always @(*) begin
  case (state)
    IDLE: nstate = crt_req ? CRT : cpu_wr_req ? WR : cpu_rd_req ? RD : IDLE;
    CRT: nstate = a_empty ? A : b_empty ? B : CRT;
    WR: nstate = cpu_wr_req ? WR : IDLE;
    RD: nstate = cpu_rd_req ? RD : IDLE;
    A: nstate = a_full_done ? IDLE : A;
    B: nstate = b_full_done ? IDLE : B;
    default: nstate = IDLE;
  endcase
  if (sync_crt_line_end) nstate = IDLE;
end
always @(posedge mem_clk or negedge hreset_n) begin
  if (!hreset_n) state <= IDLE;
  else state <= nstate;
end
assign cpu_wr_gnt = (state == WR);
assign cpu_rd_gnt = (state == RD);
assign crt_gnt = (state == A) | (state == B);
endmodule
