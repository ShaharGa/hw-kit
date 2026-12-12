module mg_05938 #(parameter N_dc = 7) (
  input CLK, input RESET, input PB,
  output DPB, output SCEN, output MCEN, output CCEN
);
  localparam INI=6'h00, W84=6'h01, SCEN_ST=6'h3C, WS=6'h20, MCEN_ST=6'h2C, CCEN_ST=6'h24,
             MCONT=6'h2D, CCR=6'h21, WFCR=6'h22;
  reg [5:0] state; reg [N_dc-1:0] dc; reg [3:0] mc;
  always @(posedge CLK or posedge RESET) begin
    if (RESET) begin state <= INI; dc <= 0; mc <= 4'd0; end
    else case (state)
      INI: begin dc <= 0; mc <= 4'd0; if (PB) state <= W84; end
      W84: begin dc <= dc + 1'b1; if (!PB) state <= INI; else if (dc[2]) state <= SCEN_ST; end
      SCEN_ST: begin dc <= 0; mc <= mc + 4'd1; state <= WS; end
      WS: begin dc <= dc + 1'b1; if (!PB) state <= CCR; else if (dc[6]) state <= MCEN_ST; end
      MCEN_ST: begin dc <= 0; mc <= mc + 4'd1; state <= CCEN_ST; end
      CCEN_ST: begin dc <= dc + 1'b1;
        if (!PB) state <= CCR; else if (dc[6] && mc == 4'd8) state <= MCONT; else if (dc[6]) state <= MCEN_ST; end
      MCONT: if (!PB) state <= CCR;
      CCR: begin dc <= 0; mc <= 4'd0; state <= WFCR; end
      WFCR: begin dc <= dc + 1'b1; if (PB) state <= WS; else if (dc[2]) state <= INI; end
      default: ;
    endcase
  end
  assign DPB = state[5]; assign SCEN = state[4]; assign MCEN = state[3]; assign CCEN = state[2];
endmodule
