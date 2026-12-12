module origen_172412 (
  input  [5:0]  Opcode,
  input  [5:0]  Function_opcode,
  input  [21:0] Alu_resultHigh,
  output reg Jrn, RegDST, ALUSrc, MemorIOtoReg, RegWrite, MemRead, MemWrite,
  output reg IORead, IOWrite, Branch, nBranch, Jmp, Jal, I_format, Sftmd,
  output reg [1:0] ALUOp
);
  always @* begin
    {Jrn, RegDST, ALUSrc, MemorIOtoReg, RegWrite, MemRead, MemWrite, IORead, IOWrite,
     Branch, nBranch, Jmp, Jal, I_format, Sftmd} = 15'd0;
    ALUOp = 2'd0;
    case (Opcode)
      6'h00: begin
        RegDST = 1'b1; RegWrite = 1'b1; Sftmd = 1'b1;
        Jrn = (Function_opcode == 6'h21);
        case (Function_opcode)
          6'h09: ALUOp = 2'd1;
          6'h02, 6'h03, 6'h04, 6'h06: ALUOp = 2'd2;
          6'h0C, 6'h0D: ALUOp = 2'd3;
          default: ALUOp = 2'd0;
        endcase
      end
      6'h23: begin ALUSrc = 1'b1; MemorIOtoReg = 1'b1; RegWrite = 1'b1; MemRead = 1'b1; end
      6'h2B: begin ALUSrc = 1'b1; MemWrite = 1'b1; end
      6'h20, 6'h21: begin ALUSrc = 1'b1; MemorIOtoReg = 1'b1; RegWrite = 1'b1; IORead = 1'b1; end
      6'h28, 6'h29: begin ALUSrc = 1'b1; IOWrite = 1'b1; end
      6'h04: begin Branch = 1'b1; ALUOp = 2'd1; end
      6'h05: begin nBranch = 1'b1; ALUOp = 2'd1; end
      6'h02: Jmp = 1'b1;
      6'h03: begin Jal = 1'b1; RegWrite = 1'b1; end
      default: begin
        I_format = 1'b1; ALUSrc = 1'b1; RegWrite = 1'b1;
        case (Opcode)
          6'h0C, 6'h0D: ALUOp = 2'd3;
          6'h0A: ALUOp = 2'd1;
          default: ALUOp = 2'd0;
        endcase
      end
    endcase
    if (Alu_resultHigh != 22'd0) begin
      MemRead = 1'b0; MemWrite = 1'b0; IORead = 1'b0; IOWrite = 1'b0;
    end
  end
endmodule
