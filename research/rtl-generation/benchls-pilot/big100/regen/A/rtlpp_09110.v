module rtlpp_09110 #(
  parameter RESET = 5'd0, FETCH = 5'd1, DECODE = 5'd2, ADD = 5'd3, SUB = 5'd4,
  parameter CMP = 5'd5, MOV = 5'd6, INC = 5'd7, DEC = 5'd8, SHL = 5'd9,
  parameter SHR = 5'd10, LD = 5'd11, STO = 5'd12, LDI = 5'd13, JE = 5'd14,
  parameter JNE = 5'd15, JC = 5'd16, JMP = 5'd17, HALT = 5'd18, ILLEGAL = 5'd31
) (
  input  wire        clk,
  input  wire        reset,
  input  wire [15:0] IR,
  input  wire        N,
  input  wire        Z,
  input  wire        C,
  output reg  [2:0]  W_Adr,
  output reg  [2:0]  R_Adr,
  output reg  [2:0]  S_Adr,
  output reg         adr_sel,
  output reg         s_sel,
  output reg         pc_ld,
  output reg         pc_inc,
  output reg         pc_sel,
  output reg         ir_ld,
  output reg         mw_en,
  output reg         rw_en,
  output reg  [3:0]  alu_op,
  output reg  [7:0]  status
);
  reg [4:0] state, nstate;
  reg pN, pZ, pC, nN, nZ, nC;
  wire [2:0] a = IR[8:6], r = IR[5:3], s = IR[2:0];
  wire [2:0] P = {pN, pZ, pC};

  always @(posedge clk or posedge reset) begin
    if (reset) begin
      state <= RESET; pN <= 1'b0; pZ <= 1'b0; pC <= 1'b0;
    end else begin
      state <= nstate; pN <= nN; pZ <= nZ; pC <= nC;
    end
  end

  always @(*) begin
    W_Adr = 3'd0; R_Adr = 3'd0; S_Adr = 3'd0;
    adr_sel = 1'b0; s_sel = 1'b0; pc_ld = 1'b0; pc_inc = 1'b0; pc_sel = 1'b0;
    ir_ld = 1'b0; mw_en = 1'b0; rw_en = 1'b0; alu_op = 4'd0; status = 8'd0;
    {nN, nZ, nC} = P;
    nstate = FETCH;
    case (state)
      RESET: begin {nN, nZ, nC} = 3'b000; status = 8'hFF; nstate = FETCH; end
      FETCH: begin pc_inc = 1'b1; ir_ld = 1'b1; status = 8'h80; nstate = DECODE; end
      DECODE: begin
        status = 8'hC0;
        case (IR[15:9])
          7'h70: nstate = ADD;
          7'h71: nstate = SUB;
          7'h72: nstate = CMP;
          7'h73: nstate = MOV;
          7'h74: nstate = SHL;
          7'h75: nstate = SHR;
          7'h76: nstate = INC;
          7'h77: nstate = DEC;
          7'h78: nstate = LD;
          7'h79: nstate = STO;
          7'h7A: nstate = LDI;
          7'h7B: nstate = HALT;
          7'h7C: nstate = JE;
          7'h7D: nstate = JNE;
          7'h7E: nstate = JC;
          7'h7F: nstate = JMP;
          default: nstate = ILLEGAL;
        endcase
      end
      ADD: begin W_Adr = a; R_Adr = r; S_Adr = s; rw_en = 1'b1; alu_op = 4'b0100; {nN, nZ, nC} = {N, Z, C}; status = {P, 5'b00000}; end
      SUB: begin W_Adr = a; R_Adr = r; S_Adr = s; rw_en = 1'b1; alu_op = 4'b0101; {nN, nZ, nC} = {N, Z, C}; status = {P, 5'b00001}; end
      CMP: begin R_Adr = r; S_Adr = s; alu_op = 4'b0101; {nN, nZ, nC} = {N, Z, C}; status = {P, 5'b00010}; end
      MOV: begin W_Adr = a; S_Adr = s; rw_en = 1'b1; alu_op = 4'b0000; status = {P, 5'b00011}; end
      SHL: begin W_Adr = a; S_Adr = s; rw_en = 1'b1; alu_op = 4'b0111; {nN, nZ, nC} = {N, Z, C}; status = {P, 5'b00100}; end
      SHR: begin W_Adr = a; S_Adr = s; rw_en = 1'b1; alu_op = 4'b0110; {nN, nZ, nC} = {N, Z, C}; status = {P, 5'b00101}; end
      INC: begin W_Adr = a; S_Adr = s; rw_en = 1'b1; alu_op = 4'b0010; {nN, nZ, nC} = {N, Z, C}; status = {P, 5'b00110}; end
      DEC: begin W_Adr = a; S_Adr = s; rw_en = 1'b1; alu_op = 4'b0011; {nN, nZ, nC} = {N, Z, C}; status = {P, 5'b00111}; end
      LD:  begin W_Adr = a; R_Adr = IR[2:0]; adr_sel = 1'b1; s_sel = 1'b1; rw_en = 1'b1; status = {P, 5'b01000}; end
      STO: begin R_Adr = a; S_Adr = s; adr_sel = 1'b1; mw_en = 1'b1; status = {P, 5'b01001}; end
      LDI: begin W_Adr = a; s_sel = 1'b1; pc_inc = 1'b1; rw_en = 1'b1; status = {P, 5'b01010}; end
      JE:  begin pc_ld = pZ; status = {P, 5'b01100}; end
      JNE: begin pc_ld = ~pZ; status = {P, 5'b01101}; end
      JC:  begin pc_ld = pC; status = {P, 5'b01110}; end
      JMP: begin S_Adr = s; pc_ld = 1'b1; pc_sel = 1'b1; status = {P, 5'b01111}; end
      HALT: begin {nN, nZ, nC} = 3'b000; status = {P, 5'b01011}; nstate = HALT; end
      ILLEGAL: begin {nN, nZ, nC} = 3'b000; status = 8'hF0; nstate = ILLEGAL; end
      default: begin nstate = state; end
    endcase
  end
endmodule
