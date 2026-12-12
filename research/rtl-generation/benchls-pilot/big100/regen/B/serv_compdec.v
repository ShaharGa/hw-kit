module serv_compdec (
  input             i_clk,
  input      [31:0] i_instr,
  input             i_ack,
  output     [31:0] o_instr,
  output reg        o_iscomp
);
  wire [31:0] i = i_instr;
  wire s = i[12];
  wire [1:0] q = i[1:0];
  wire [2:0] f3 = i[15:13];
  wire [1:0] f2 = i[15:14];
  wire [4:0] rd = i[11:7];
  wire [4:0] r2 = i[6:2];
  wire ill = (q == 2'b11) | ((q == 2'b00) & (f2 == 2'b10));
  reg [31:0] x;
  reg [6:0] f7;
  reg [2:0] f3o;

  always @* begin
    x = 32'd0;
    f7 = (i[6:5] == 2'b00) ? 7'h20 : 7'h00;
    case (i[6:5])
      2'd0: f3o = 3'd0;
      2'd1: f3o = 3'd4;
      2'd2: f3o = 3'd6;
      default: f3o = 3'd7;
    endcase
    case (q)
      2'b00: begin
        if (f2 == 2'd0) x = {2'b0, i[10:7], i[12:11], i[5], i[6], 2'b0, 5'd2, 3'b0, 2'b01, i[4:2], 7'h13};
        else if (f2 == 2'd1) x = {5'b0, i[5], i[12:10], i[6], 2'b0, 2'b01, i[9:7], 3'b010, 2'b01, i[4:2], 7'h03};
        else x = {5'b0, i[5], i[12], 2'b01, i[4:2], 2'b01, i[9:7], 3'b010, i[11:10], i[6], 2'b0, 7'h23};
      end
      2'b01: begin
        case (f3)
          3'd0: x = {{6{s}}, s, r2, rd, 3'b0, rd, 7'h13};
          3'd1, 3'd5: x = {s, i[8], i[10:9], i[6], i[7], i[2], i[11], i[5:3], {9{s}}, 4'b0, ~i[15], 7'h6F};
          3'd2: x = {{6{s}}, s, r2, 5'b0, 3'b0, rd, 7'h13};
          3'd3: begin
            if (rd == 5'd2) x = {{3{s}}, i[4:3], i[5], i[2], i[6], 4'b0, 5'd2, 3'b0, 5'd2, 7'h13};
            else x = {{15{s}}, r2, rd, 7'h37};
          end
          3'd4: begin
            if (i[11:10] == 2'd0 || i[11:10] == 2'd1)
              x = {1'b0, i[10], 5'b0, r2, 2'b01, i[9:7], 3'b101, 2'b01, i[9:7], 7'h13};
            else if (i[11:10] == 2'd2)
              x = {{6{s}}, s, r2, 2'b01, i[9:7], 3'b111, 2'b01, i[9:7], 7'h13};
            else
              x = {f7, 2'b01, i[4:2], 2'b01, i[9:7], f3o, 2'b01, i[9:7], 7'h33};
          end
          default: x = {{4{s}}, i[6:5], i[2], 5'b0, 2'b01, i[9:7], 2'b0, i[13], i[11:10], i[4:3], s, 7'h63};
        endcase
      end
      2'b10: begin
        if (f2 == 2'd0) x = {7'b0, r2, rd, 3'b001, rd, 7'h13};
        else if (f2 == 2'd1) x = {4'b0, i[3:2], s, i[6:4], 2'b0, 5'd2, 3'b010, rd, 7'h03};
        else if (f2 == 2'd3) x = {4'b0, i[8:7], s, r2, 5'd2, 3'b010, i[11:9], 2'b0, 7'h23};
        else if (!s) x = (r2 != 5'd0) ? {7'b0, r2, 5'b0, 3'b0, rd, 7'h33} : {12'b0, rd, 8'b0, 7'h67};
        else if (r2 != 5'd0) x = {7'b0, r2, rd, 3'b0, rd, 7'h33};
        else if (rd == 5'd0) x = 32'h00100073;
        else x = {12'b0, rd, 3'b0, 5'd1, 7'h67};
      end
      default: x = i;
    endcase
  end

  assign o_instr = ill ? i_instr : x;

  always @(posedge i_clk)
    if (i_ack) o_iscomp <= ~ill;
endmodule
