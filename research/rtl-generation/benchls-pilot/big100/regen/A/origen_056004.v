module origen_056004 (
  input  wire       clk,
  input  wire       reset,
  input  wire [5:0] opcode,
  input  wire [5:0] funct,
  input  wire       zero,
  output reg        pc_load,
  output reg        write,
  output reg  [5:0] alu_funct,
  output reg        rd_mux_s,
  output reg        op2_mux_s,
  output reg        branch_mux_s,
  output reg        j_mux_s
);
  localparam IF = 3'd0, ID = 3'd1, EX = 3'd2, WB = 3'd3;
  localparam RT = 6'b000000, ADDI = 6'b001000, BEQ = 6'b000100, J = 6'b000010;
  reg [2:0] state, nstate;
  always @(posedge clk or posedge reset) begin
    if (reset) state <= IF;
    else state <= nstate;
  end
  always @(*) begin
    pc_load = 0; write = 0; alu_funct = 6'd0; rd_mux_s = 0; op2_mux_s = 0;
    branch_mux_s = 0; j_mux_s = 0; nstate = IF;
    case (state)
      IF: nstate = ID;
      ID: case (opcode)
        RT, ADDI: nstate = EX;
        BEQ: begin nstate = EX; op2_mux_s = 1; end
        J: begin nstate = IF; pc_load = 1; j_mux_s = 1; end
        default: nstate = IF;
      endcase
      EX: case (opcode)
        RT: begin alu_funct = funct; nstate = WB; end
        ADDI: begin alu_funct = 6'b100000; op2_mux_s = 1; nstate = WB; end
        BEQ: begin alu_funct = 6'b100010; branch_mux_s = zero; pc_load = zero; nstate = IF; end
        default: nstate = IF;
      endcase
      WB: begin
        if (opcode == RT) begin write = 1; rd_mux_s = 1; end
        else if (opcode == ADDI) write = 1;
        nstate = IF;
      end
      default: nstate = IF;
    endcase
  end
endmodule
