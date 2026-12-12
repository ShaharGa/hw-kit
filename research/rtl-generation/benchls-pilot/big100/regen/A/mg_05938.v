module mg_05938 #(parameter N_dc = 7) (
  input CLK, input RESET, input PB, output DPB, output SCEN, output MCEN, output CCEN
);
  localparam INI=6'b000000, W84=6'b000001, SCEN_st=6'b111100, WS=6'b100000, MCEN_st=6'b101100,
             CCEN_st=6'b100100, MCEN_cont=6'b101101, CCR=6'b100001, WFCR=6'b100010;
  reg [5:0] state; reg [N_dc-1:0] dc; reg [3:0] mc;
  assign DPB = state[5]; assign SCEN = state[4]; assign MCEN = state[3]; assign CCEN = state[2];
  always @(posedge CLK or posedge RESET) begin
    if (RESET) state <= INI;
    else case (state)
      INI: begin dc <= 0; mc <= 0; if (PB) state <= W84; end
      W84: begin dc <= dc + 1'b1; if (!PB) state <= INI; else if (dc[2]) state <= SCEN_st; end
      SCEN_st: begin dc <= 0; mc <= mc + 1'b1; state <= WS; end
      WS: begin dc <= dc + 1'b1; if (!PB) state <= CCR; else if (dc[6]) state <= MCEN_st; end
      MCEN_st: begin dc <= 0; mc <= mc + 1'b1; state <= CCEN_st; end
      CCEN_st: begin dc <= dc + 1'b1; if (!PB) state <= CCR; else if (dc[6]) state <= (mc == 4'd8) ? MCEN_cont : MCEN_st; end
      MCEN_cont: if (!PB) state <= CCR;
      CCR: begin dc <= 0; mc <= 0; state <= WFCR; end
      WFCR: begin dc <= dc + 1'b1; if (PB) state <= WS; else if (dc[2]) state <= INI; end
      default: ;
    endcase
  end
endmodule
