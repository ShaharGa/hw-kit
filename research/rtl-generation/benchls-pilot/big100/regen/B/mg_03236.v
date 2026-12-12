module mg_03236 (
  input clk, input rst,
  input OUT_rep_rdy,
  input v_dc_rep, input v_mem_rep,
  input [15:0] dc_rep_flit, input [15:0] mem_rep_flit,
  input [1:0] dc_rep_ctrl, input [1:0] mem_rep_ctrl,
  output reg ack_OUT_rep, output reg ack_dc_rep, output reg ack_mem_rep,
  output reg [1:0] select
);
  localparam IDLE = 3'b001, DC = 3'b010, MEM = 3'b100;
  localparam nack = 5'b10101, SCflu = 5'b11100;
  reg [2:0] state, nstate; reg pri, npri;
  wire dc_end = (dc_rep_ctrl == 2'b11) ||
                (dc_rep_ctrl == 2'b01 && (dc_rep_flit[9:5] == SCflu || dc_rep_flit[9:5] == nack));
  wire mem_end = (mem_rep_ctrl == 2'b11) ||
                 (mem_rep_ctrl == 2'b01 && (mem_rep_flit[9:5] == SCflu || mem_rep_flit[9:5] == nack));
  always @(*) begin
    nstate = state; npri = pri;
    ack_OUT_rep = 1'b0; ack_dc_rep = 1'b0; ack_mem_rep = 1'b0; select = 2'b00;
    case (state)
      IDLE: begin
        if (v_dc_rep & v_mem_rep) begin nstate = pri ? DC : MEM; npri = ~pri; end
        else if (v_mem_rep) nstate = MEM;
        else if (v_dc_rep) nstate = DC;
      end
      DC: if (OUT_rep_rdy) begin
        ack_OUT_rep = 1'b1; ack_dc_rep = 1'b1; select = 2'b01;
        nstate = dc_end ? IDLE : DC;
      end
      MEM: if (OUT_rep_rdy) begin
        ack_OUT_rep = 1'b1; ack_mem_rep = 1'b1; select = 2'b10;
        nstate = mem_end ? IDLE : MEM;
      end
      default: ;
    endcase
  end
  always @(posedge clk) begin
    if (rst) begin state <= IDLE; pri <= 1'b0; end
    else begin state <= nstate; pri <= npri; end
  end
endmodule
