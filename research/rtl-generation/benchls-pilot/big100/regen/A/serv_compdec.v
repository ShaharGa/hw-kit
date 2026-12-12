module serv_compdec (
  input  wire        i_clk,
  input  wire [31:0] i_instr,
  input  wire        i_ack,
  output wire [31:0] o_instr,
  output reg         o_iscomp
);
  localparam [6:0] LOAD = 7'b0000011, OPIMM = 7'b0010011, STORE = 7'b0100011,
                   OP = 7'b0110011, LUI = 7'b0110111, BRANCH = 7'b1100011,
                   JALR = 7'b1100111, JAL = 7'b1101111;
  wire [31:0] c = i_instr;
  wire illegal = (c[1:0] == 2'b11) || ((c[1:0] == 2'b00) && (c[15:14] == 2'b10));
  reg [31:0] e;
  reg [6:0] F;
  reg [2:0] G;
  always @(*) begin
    case (c[6:5])
      2'b00: begin F = 7'b0100000; G = 3'b000; end
      2'b01: begin F = 7'b0000000; G = 3'b100; end
      2'b10: begin F = 7'b0000000; G = 3'b110; end
      default: begin F = 7'b0000000; G = 3'b111; end
    endcase
    e = i_instr;
    case (c[1:0])
      2'b00: case (c[15:14])
        2'b00: e = {2'b00, c[10:7], c[12:11], c[5], c[6], 2'b00, 5'b00010, 3'b000, 2'b01, c[4:2], OPIMM};
        2'b01: e = {5'b0, c[5], c[12:10], c[6], 2'b00, 2'b01, c[9:7], 3'b010, 2'b01, c[4:2], LOAD};
        2'b11: e = {5'b0, c[5], c[12], 2'b01, c[4:2], 2'b01, c[9:7], 3'b010, c[11:10], c[6], 2'b00, STORE};
        default: e = i_instr;
      endcase
      2'b01: case (c[15:13])
        3'b000: e = {{7{c[12]}}, c[6:2], c[11:7], 3'b000, c[11:7], OPIMM};
        3'b001, 3'b101: e = {c[12], c[8], c[10:9], c[6], c[7], c[2], c[11], c[5:3], {9{c[12]}}, 4'b0000, ~c[15], JAL};
        3'b010: e = {{7{c[12]}}, c[6:2], 5'b00000, 3'b000, c[11:7], OPIMM};
        3'b011: if (c[11:7] == 5'b00010)
                  e = {{3{c[12]}}, c[4:3], c[5], c[2], c[6], 4'b0000, 5'b00010, 3'b000, 5'b00010, OPIMM};
                else
                  e = {{15{c[12]}}, c[6:2], c[11:7], LUI};
        3'b110, 3'b111: e = {{4{c[12]}}, c[6:5], c[2], 5'b00000, 2'b01, c[9:7], 2'b00, c[13], c[11:10], c[4:3], c[12], BRANCH};
        default: case (c[11:10])
          2'b00, 2'b01: e = {1'b0, c[10], 5'b00000, c[6:2], 2'b01, c[9:7], 3'b101, 2'b01, c[9:7], OPIMM};
          2'b10: e = {{7{c[12]}}, c[6:2], 2'b01, c[9:7], 3'b111, 2'b01, c[9:7], OPIMM};
          default: e = {F, 2'b01, c[4:2], 2'b01, c[9:7], G, 2'b01, c[9:7], OP};
        endcase
      endcase
      2'b10: case (c[15:14])
        2'b00: e = {7'b0, c[6:2], c[11:7], 3'b001, c[11:7], OPIMM};
        2'b01: e = {4'b0, c[3:2], c[12], c[6:4], 2'b00, 5'b00010, 3'b010, c[11:7], LOAD};
        2'b11: e = {4'b0, c[8:7], c[12], c[6:2], 5'b00010, 3'b010, c[11:9], 2'b00, STORE};
        default: begin
          if (!c[12]) begin
            if (c[6:2] != 5'd0) e = {7'b0, c[6:2], 5'b00000, 3'b000, c[11:7], OP};
            else e = {12'b0, c[11:7], 3'b000, 5'b00000, JALR};
          end else begin
            if (c[6:2] != 5'd0) e = {7'b0, c[6:2], c[11:7], 3'b000, c[11:7], OP};
            else if (c[11:7] == 5'd0) e = 32'h00100073;
            else e = {12'b0, c[11:7], 3'b000, 5'b00001, JALR};
          end
        end
      endcase
      default: e = i_instr;
    endcase
  end
  assign o_instr = illegal ? i_instr : e;
  always @(posedge i_clk) if (i_ack) o_iscomp <= ~illegal;
endmodule
