module origen_218264 #(
  parameter BUF_NUM = 0,
  parameter BUF_SIZE = 256
) (
  input clk, input rst,
  input [31:0] ctrl_word,
  input go,
  output reg done, output reg error, output reg idle,
  output reg en_o, output reg we_o,
  output [9:0] addr_o,
  input [31:0] dat_from_buf,
  output reg [31:0] dat_to_buf,
  input [31:0] wr_data_i,
  input [7:0] wr_flags_i,
  input wr_ready_i, input rd_ready_i,
  output wr_ready_o,
  output [31:0] rd_data_o,
  output [7:0] rd_flags_o,
  output rd_ready_o
);
  localparam IDLE=3'd0, PRE_READ=3'd1, READING=3'd2, WRITING=3'd3, ERROR=3'd4, DONE=3'd5;
  reg [2:0] state; reg [9:0] addr; reg [1:0] mode;
  always @(*) begin
    en_o = 1'b0; we_o = 1'b0; dat_to_buf = 32'd0;
    case (state)
      PRE_READ: en_o = 1'b1;
      READING: begin en_o = 1'b1; dat_to_buf = dat_from_buf; end
      WRITING: begin en_o = 1'b1; we_o = 1'b1; dat_to_buf = wr_data_i; end
      default: ;
    endcase
  end
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      state <= IDLE; addr <= 10'd0; mode <= 2'd0; done <= 1'b0; error <= 1'b0; idle <= 1'b1;
    end else case (state)
      IDLE: if (go && ctrl_word[31:29] == BUF_NUM) begin
              mode <= ctrl_word[1:0]; addr <= 10'd0; idle <= 1'b0;
              state <= (ctrl_word[1:0] == 2'd1) ? PRE_READ : WRITING;
            end else idle <= 1'b1;
      PRE_READ: state <= READING;
      READING: if (rd_ready_i) begin
                 if (addr == BUF_SIZE - 1) begin addr <= 10'd0; state <= (mode == 2'd3) ? WRITING : DONE; end
                 else addr <= addr + 10'd1;
               end
      WRITING: if (wr_ready_i) begin
                 if (addr == BUF_SIZE - 1) begin addr <= 10'd0; state <= (mode == 2'd3) ? READING : DONE; end
                 else addr <= addr + 10'd1;
               end
      ERROR: state <= DONE;
      DONE: begin state <= IDLE; done <= 1'b1; error <= 1'b0; idle <= 1'b1; end
      default: state <= IDLE;
    endcase
  end
  assign addr_o = addr;
  assign wr_ready_o = (state == WRITING);
  assign rd_ready_o = (state == READING);
  assign rd_data_o = dat_to_buf;
  assign rd_flags_o = (state == READING) ? wr_flags_i : 8'd0;
endmodule
