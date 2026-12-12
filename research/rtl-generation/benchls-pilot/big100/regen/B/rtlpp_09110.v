module rtlpp_09110 #(
  parameter RESET = 5'd0, FETCH = 5'd1, DECODE = 5'd2, ADD = 5'd3, SUB = 5'd4, CMP = 5'd5,
  parameter MOV = 5'd6, INC = 5'd7, DEC = 5'd8, SHL = 5'd9, SHR = 5'd10, LD = 5'd11,
  parameter STO = 5'd12, LDI = 5'd13, JE = 5'd14, JNE = 5'd15, JC = 5'd16, JMP = 5'd17,
  parameter HALT = 5'd18, ILLEGAL_OP = 5'd31
) (
  input             clk,
  input             reset,
  input      [15:0] IR,
  input             N,
  input             Z,
  input             C,
  output reg [2:0]  W_Adr,
  output reg [2:0]  R_Adr,
  output reg [2:0]  S_Adr,
  output reg        adr_sel,
  output reg        s_sel,
  output reg        pc_ld,
  output reg        pc_inc,
  output reg        pc_sel,
  output reg        ir_ld,
  output reg        mw_en,
  output reg        rw_en,
  output reg [3:0]  alu_op,
  output reg [7:0]  status
);
  reg [4:0] state, nxt;
  reg psN, psZ, psC;
  reg [2:0] ns;
  wire [2:0] P = {psN, psZ, psC};
  wire [2:0] fl = {N, Z, C};
  wire [2:0] a = IR[8:6], r = IR[5:3], b = IR[2:0];

  always @(posedge clk or posedge reset) begin
    if (reset) begin
      state <= RESET; {psN, psZ, psC} <= 3'b000;
    end else begin
      state <= nxt; {psN, psZ, psC} <= ns;
    end
  end

  always @* begin
    W_Adr = 3'd0; R_Adr = 3'd0; S_Adr = 3'd0;
    adr_sel = 1'b0; s_sel = 1'b0; pc_ld = 1'b0; pc_inc = 1'b0; pc_sel = 1'b0;
    ir_ld = 1'b0; mw_en = 1'b0; rw_en = 1'b0; alu_op = 4'd0; status = 8'd0;
    ns = P; nxt = FETCH;
    case (state)
      RESET:  begin status = 8'hFF; ns = 3'b000; end
      FETCH:  begin status = 8'h80; pc_inc = 1'b1; ir_ld = 1'b1; nxt = DECODE; end
      DECODE: begin
        status = 8'hC0;
        case (IR[15:9])
          7'h70: nxt = ADD;  7'h71: nxt = SUB;  7'h72: nxt = CMP;  7'h73: nxt = MOV;
          7'h74: nxt = SHL;  7'h75: nxt = SHR;  7'h76: nxt = INC;  7'h77: nxt = DEC;
          7'h78: nxt = LD;   7'h79: nxt = STO;  7'h7A: nxt = LDI;  7'h7B: nxt = HALT;
          7'h7C: nxt = JE;   7'h7D: nxt = JNE;  7'h7E: nxt = JC;   7'h7F: nxt = JMP;
          default: nxt = ILLEGAL_OP;
        endcase
      end
      ADD: begin W_Adr = a; R_Adr = r; S_Adr = b; rw_en = 1'b1; alu_op = 4'd4; ns = fl; status = {P, 5'd0}; end
      SUB: begin W_Adr = a; R_Adr = r; S_Adr = b; rw_en = 1'b1; alu_op = 4'd5; ns = fl; status = {P, 5'd1}; end
      CMP: begin R_Adr = r; S_Adr = b; alu_op = 4'd5; ns = fl; status = {P, 5'd2}; end
      MOV: begin W_Adr = a; S_Adr = b; rw_en = 1'b1; status = {P, 5'd3}; end
      SHL: begin W_Adr = a; S_Adr = b; rw_en = 1'b1; alu_op = 4'd7; ns = fl; status = {P, 5'd4}; end
      SHR: begin W_Adr = a; S_Adr = b; rw_en = 1'b1; alu_op = 4'd6; ns = fl; status = {P, 5'd5}; end
      INC: begin W_Adr = a; S_Adr = b; rw_en = 1'b1; alu_op = 4'd2; ns = fl; status = {P, 5'd6}; end
      DEC: begin W_Adr = a; S_Adr = b; rw_en = 1'b1; alu_op = 4'd3; ns = fl; status = {P, 5'd7}; end
      LD:  begin W_Adr = a; R_Adr = b; adr_sel = 1'b1; s_sel = 1'b1; rw_en = 1'b1; status = {P, 5'd8}; end
      STO: begin R_Adr = a; S_Adr = b; adr_sel = 1'b1; mw_en = 1'b1; status = {P, 5'd9}; end
      LDI: begin W_Adr = a; s_sel = 1'b1; pc_inc = 1'b1; rw_en = 1'b1; status = {P, 5'd10}; end
      JE:  begin pc_ld = psZ;  status = {P, 5'd12}; end
      JNE: begin pc_ld = ~psZ; status = {P, 5'd13}; end
      JC:  begin pc_ld = psC;  status = {P, 5'd14}; end
      JMP: begin S_Adr = b; pc_ld = 1'b1; pc_sel = 1'b1; status = {P, 5'd15}; end
      HALT: begin status = {P, 5'd11}; ns = 3'b000; nxt = HALT; end
      ILLEGAL_OP: begin status = 8'hF0; ns = 3'b000; nxt = ILLEGAL_OP; end
      default: ;
    endcase
  end
endmodule
