module origen_056004 (
  input            clk,
  input            reset,
  input      [5:0] opcode,
  input      [5:0] funct,
  input            zero,
  output reg [5:0] alu_funct,
  output reg       pc_load,
  output reg       write,
  output reg       rd_mux_s,
  output reg       op2_mux_s,
  output reg       branch_mux_s,
  output reg       j_mux_s
);
  localparam IF = 3'd0, ID = 3'd1, EX = 3'd2, WB = 3'd3;
  localparam R = 6'd0, ADDI = 6'd8, BEQ = 6'd4, J = 6'd2;
  reg [2:0] state, nxt;

  always @(posedge clk or posedge reset)
    if (reset) state <= IF;
    else state <= nxt;

  always @* begin
    alu_funct = 6'd0; pc_load = 1'b0; write = 1'b0; rd_mux_s = 1'b0;
    op2_mux_s = 1'b0; branch_mux_s = 1'b0; j_mux_s = 1'b0;
    nxt = IF;
    case (state)
      IF: nxt = ID;
      ID: begin
        if (opcode == R || opcode == ADDI) nxt = EX;
        else if (opcode == BEQ) begin nxt = EX; op2_mux_s = 1'b1; end
        else if (opcode == J) begin pc_load = 1'b1; j_mux_s = 1'b1; end
      end
      EX: begin
        if (opcode == R) begin alu_funct = funct; nxt = WB; end
        else if (opcode == ADDI) begin alu_funct = 6'h20; op2_mux_s = 1'b1; nxt = WB; end
        else if (opcode == BEQ) begin alu_funct = 6'h22; branch_mux_s = zero; pc_load = zero; end
      end
      WB: begin
        if (opcode == R) begin write = 1'b1; rd_mux_s = 1'b1; end
        else if (opcode == ADDI) write = 1'b1;
      end
      default: nxt = IF;
    endcase
  end
endmodule
