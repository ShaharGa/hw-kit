module origen_218264 #(parameter BUF_NUM = 0, parameter BUF_SIZE = 256) (
  input clk, input rst, input [31:0] ctrl_word, input go, output done, output error, output idle,
  output en_o, output we_o, output [9:0] addr_o, output [31:0] dat_to_buf, input [31:0] dat_from_buf,
  input [31:0] wr_data_i, input [7:0] wr_flags_i, input wr_ready_i, output wr_ready_o,
  output [31:0] rd_data_o, output [7:0] rd_flags_o, output rd_ready_o, input rd_ready_i
);
  localparam IDLE=3'd0, PRE_READ=3'd1, READING=3'd2, WRITING=3'd3, ERROR=3'd4, DONE=3'd5;
  reg [2:0] state; reg [31:0] ctrl; reg [9:0] addr; reg done_r, error_r, idle_r;
  always @(posedge clk or posedge rst) begin
    if (rst) begin state <= IDLE; ctrl <= 0; addr <= 0; done_r <= 0; error_r <= 0; idle_r <= 1'b1; end
    else case (state)
      IDLE: if (go && ctrl_word[31:29] == BUF_NUM) begin
          ctrl <= ctrl_word; addr <= 0; idle_r <= 1'b0;
          state <= (ctrl_word[1:0] == 2'b01) ? PRE_READ : WRITING;
        end else idle_r <= 1'b1;
      PRE_READ: state <= READING;
      READING: if (rd_ready_i) begin
          if (addr == BUF_SIZE-1) begin addr <= 0; state <= (ctrl[1:0] == 2'b11) ? WRITING : DONE; end
          else addr <= addr + 10'd1;
        end
      WRITING: if (wr_ready_i) begin
          if (addr == BUF_SIZE-1) begin addr <= 0; state <= (ctrl[1:0] == 2'b11) ? READING : DONE; end
          else addr <= addr + 10'd1;
        end
      ERROR: state <= DONE;
      DONE: begin state <= IDLE; done_r <= 1'b1; idle_r <= 1'b1; error_r <= 1'b0; end
      default: state <= IDLE;
    endcase
  end
  assign en_o = (state == PRE_READ) | (state == READING) | (state == WRITING);
  assign we_o = (state == WRITING);
  assign dat_to_buf = (state == READING) ? dat_from_buf : (state == WRITING) ? wr_data_i : 32'd0;
  assign rd_data_o = dat_to_buf;
  assign addr_o = addr;
  assign wr_ready_o = (state == WRITING);
  assign rd_ready_o = (state == READING);
  assign rd_flags_o = (state == READING) ? wr_flags_i : 8'd0;
  assign done = done_r; assign error = error_r; assign idle = idle_r;
endmodule
