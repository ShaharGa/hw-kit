module origen_172412 (
  input  wire [5:0]  Opcode,
  input  wire [5:0]  Function_opcode,
  input  wire [21:0] Alu_resultHigh,
  output reg         Jrn,
  output reg         RegDST,
  output reg         ALUSrc,
  output reg         MemorIOtoReg,
  output reg         RegWrite,
  output reg         MemRead,
  output reg         MemWrite,
  output reg         IORead,
  output reg         IOWrite,
  output reg         Branch,
  output reg         nBranch,
  output reg         Jmp,
  output reg         Jal,
  output reg         I_format,
  output reg         Sftmd,
  output reg  [1:0]  ALUOp
);
  always @(*) begin
    Jrn = 0; RegDST = 0; ALUSrc = 0; MemorIOtoReg = 0; RegWrite = 0; MemRead = 0;
    MemWrite = 0; IORead = 0; IOWrite = 0; Branch = 0; nBranch = 0; Jmp = 0; Jal = 0;
    I_format = 0; Sftmd = 0; ALUOp = 2'b00;
    case (Opcode)
      6'b000000: begin
        RegDST = 1; RegWrite = 1; Sftmd = 1;
        case (Function_opcode)
          6'b001001: ALUOp = 2'b01;
          6'b000010, 6'b000011, 6'b000100, 6'b000110: ALUOp = 2'b10;
          6'b001101, 6'b001100: ALUOp = 2'b11;
          default: ALUOp = 2'b00;
        endcase
        Jrn = (Function_opcode == 6'b100001);
      end
      6'b100011: begin ALUSrc = 1; MemorIOtoReg = 1; RegWrite = 1; MemRead = 1; end
      6'b101011: begin ALUSrc = 1; MemWrite = 1; end
      6'b100000, 6'b100001: begin ALUSrc = 1; MemorIOtoReg = 1; RegWrite = 1; IORead = 1; end
      6'b101000, 6'b101001: begin ALUSrc = 1; IOWrite = 1; end
      6'b000100: begin Branch = 1; ALUOp = 2'b01; end
      6'b000101: begin nBranch = 1; ALUOp = 2'b01; end
      6'b000010: Jmp = 1;
      6'b000011: begin Jal = 1; RegWrite = 1; end
      default: begin
        I_format = 1; ALUSrc = 1; RegWrite = 1;
        if (Opcode == 6'b001100 || Opcode == 6'b001101) ALUOp = 2'b11;
        else if (Opcode == 6'b001010) ALUOp = 2'b01;
        else ALUOp = 2'b00;
      end
    endcase
    if (Alu_resultHigh != 22'd0) begin
      MemRead = 0; MemWrite = 0; IORead = 0; IOWrite = 0;
    end
  end
endmodule
