module mg_03236 #(
  parameter arbiter_idle = 3'b001, parameter dc_uploading = 3'b010, parameter mem_uploading = 3'b100,
  parameter nackrep_cmd = 5'b10101, parameter SCflurep_cmd = 5'b11100
) (
  input clk, input rst, input OUT_rep_rdy, input v_dc_rep, input v_mem_rep,
  input [15:0] dc_rep_flit, input [15:0] mem_rep_flit, input [1:0] dc_rep_ctrl, input [1:0] mem_rep_ctrl,
  output reg ack_OUT_rep, output reg ack_dc_rep, output reg ack_mem_rep, output reg [1:0] select
);
  reg [2:0] state, nstate; reg priority1, npri;
  always @(*) begin
    ack_OUT_rep = 1'b0; ack_dc_rep = 1'b0; ack_mem_rep = 1'b0; select = 2'b00;
    nstate = state; npri = priority1;
    case (state)
      arbiter_idle: begin
        if (v_dc_rep && v_mem_rep) begin
          npri = ~priority1;
          nstate = priority1 ? dc_uploading : mem_uploading;
        end else if (v_mem_rep) nstate = mem_uploading;
        else if (v_dc_rep) nstate = dc_uploading;
      end
      dc_uploading: if (OUT_rep_rdy) begin
        ack_OUT_rep = 1'b1; ack_dc_rep = 1'b1; select = 2'b01;
        if (dc_rep_ctrl == 2'b11 || (dc_rep_ctrl == 2'b01 &&
            (dc_rep_flit[9:5] == SCflurep_cmd || dc_rep_flit[9:5] == nackrep_cmd))) nstate = arbiter_idle;
      end
      mem_uploading: if (OUT_rep_rdy) begin
        ack_OUT_rep = 1'b1; ack_mem_rep = 1'b1; select = 2'b10;
        if (mem_rep_ctrl == 2'b11 || (mem_rep_ctrl == 2'b01 &&
            (mem_rep_flit[9:5] == SCflurep_cmd || mem_rep_flit[9:5] == nackrep_cmd))) nstate = arbiter_idle;
      end
      default: ;
    endcase
  end
  always @(posedge clk) begin
    if (rst) begin state <= arbiter_idle; priority1 <= 1'b0; end
    else begin state <= nstate; priority1 <= npri; end
  end
endmodule
