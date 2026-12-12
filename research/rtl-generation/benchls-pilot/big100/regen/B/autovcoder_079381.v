module autovcoder_079381 (
  input rst,
  input clk2,
  input clk_20m,
  input wrmenu,
  input down,
  input up,
  output reg [7:0] dbi,
  output reg wr,
  output reg dr,
  output reg [7:0] direc
);
  reg [6:0] estado = 7'd0;
  reg [6:0] nestado = 7'd0;
  initial begin wr = 1'b0; dr = 1'b0; dbi = 8'd0; direc = 8'd0; end

  always @(negedge clk_20m) begin
    case (estado)
      7'd0:  nestado <= wrmenu ? 7'd51 : 7'd0;
      7'd51: nestado <= 7'd1;
      7'd50: nestado <= 7'd0;
      default: nestado <= estado + 7'd1;
    endcase
  end

  always @(posedge clk2) begin
    if (rst) estado <= 7'd0;
    else estado <= nestado;
  end

  always @(*) begin
    case (estado)
      7'd0: begin wr = 1'b0; dr = 1'b0; end
      7'd1, 7'd2, 7'd3: begin wr = 1'b0; dr = 1'b1; direc = 8'h81; end
      7'd21: begin wr = 1'b0; dr = 1'b1; direc = 8'h96; end
      7'd38: begin wr = 1'b0; dr = 1'b1; direc = 8'hD8; end
      7'd51: begin wr = 1'b0; dr = 1'b1; direc = 8'h01; end
      7'd4: begin wr = 1'b1; dr = 1'b0; dbi = 8'h55; end
      7'd5: begin wr = 1'b1; dr = 1'b0; dbi = 8'h73; end
      7'd6: begin wr = 1'b1; dr = 1'b0; dbi = 8'h75; end
      7'd7: begin wr = 1'b1; dr = 1'b0; dbi = 8'h61; end
      7'd8: begin wr = 1'b1; dr = 1'b0; dbi = 8'h72; end
      7'd9: begin wr = 1'b1; dr = 1'b0; dbi = 8'h69; end
      7'd10: begin wr = 1'b1; dr = 1'b0; dbi = 8'h6F; end
      7'd11: begin wr = 1'b1; dr = 1'b0; dbi = 8'h20; end
      7'd12: begin wr = 1'b1; dr = 1'b0; dbi = 8'h6E; end
      7'd13: begin wr = 1'b1; dr = 1'b0; dbi = 8'h6F; end
      7'd14: begin wr = 1'b1; dr = 1'b0; dbi = 8'h20; end
      7'd15: begin wr = 1'b1; dr = 1'b0; dbi = 8'h65; end
      7'd16: begin wr = 1'b1; dr = 1'b0; dbi = 8'h78; end
      7'd17: begin wr = 1'b1; dr = 1'b0; dbi = 8'h69; end
      7'd18: begin wr = 1'b1; dr = 1'b0; dbi = 8'h73; end
      7'd19: begin wr = 1'b1; dr = 1'b0; dbi = 8'h74; end
      7'd20: begin wr = 1'b1; dr = 1'b0; dbi = 8'h65; end
      7'd22: begin wr = 1'b1; dr = 1'b0; dbi = 8'h49; end
      7'd23: begin wr = 1'b1; dr = 1'b0; dbi = 8'h6E; end
      7'd24: begin wr = 1'b1; dr = 1'b0; dbi = 8'h74; end
      7'd25: begin wr = 1'b1; dr = 1'b0; dbi = 8'h65; end
      7'd26: begin wr = 1'b1; dr = 1'b0; dbi = 8'h6E; end
      7'd27: begin wr = 1'b1; dr = 1'b0; dbi = 8'h74; end
      7'd28: begin wr = 1'b1; dr = 1'b0; dbi = 8'h65; end
      7'd29: begin wr = 1'b1; dr = 1'b0; dbi = 8'h20; end
      7'd30: begin wr = 1'b1; dr = 1'b0; dbi = 8'h64; end
      7'd31: begin wr = 1'b1; dr = 1'b0; dbi = 8'h65; end
      7'd32: begin wr = 1'b1; dr = 1'b0; dbi = 8'h20; end
      7'd33: begin wr = 1'b1; dr = 1'b0; dbi = 8'h6E; end
      7'd34: begin wr = 1'b1; dr = 1'b0; dbi = 8'h75; end
      7'd35: begin wr = 1'b1; dr = 1'b0; dbi = 8'h65; end
      7'd36: begin wr = 1'b1; dr = 1'b0; dbi = 8'h76; end
      7'd37: begin wr = 1'b1; dr = 1'b0; dbi = 8'h6F; end
      7'd39: begin wr = 1'b1; dr = 1'b0; dbi = 8'h50; end
      7'd40: begin wr = 1'b1; dr = 1'b0; dbi = 8'h72; end
      7'd41: begin wr = 1'b1; dr = 1'b0; dbi = 8'h65; end
      7'd42: begin wr = 1'b1; dr = 1'b0; dbi = 8'h73; end
      7'd43: begin wr = 1'b1; dr = 1'b0; dbi = 8'h69; end
      7'd44: begin wr = 1'b1; dr = 1'b0; dbi = 8'h6F; end
      7'd45: begin wr = 1'b1; dr = 1'b0; dbi = 8'h6E; end
      7'd46: begin wr = 1'b1; dr = 1'b0; dbi = 8'h65; end
      7'd47: begin wr = 1'b1; dr = 1'b0; dbi = 8'h20; end
      7'd48: begin wr = 1'b1; dr = 1'b0; dbi = 8'h28; end
      7'd49: begin wr = 1'b1; dr = 1'b0; dbi = 8'h30; end
      7'd50: begin wr = 1'b1; dr = 1'b0; dbi = 8'h29; end
      default: ;
    endcase
  end
endmodule
