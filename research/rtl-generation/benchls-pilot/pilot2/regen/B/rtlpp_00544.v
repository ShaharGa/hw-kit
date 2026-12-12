module rtlpp_00544 (
  input             tck,
  input             reset_n,
  input             tdi,
  input      [1:0]  ir_in,
  input             vs_cdr,
  input             vs_sdr,
  input             vs_uir,
  input      [31:0] MonDReg,
  input      [31:0] break_readreg,
  input      [35:0] tracemem_trcdata,
  input      [6:0]  trc_im_addr,
  input             debugack,
  input             monitor_ready,
  input             monitor_error,
  input             resetlatch,
  input             tracemem_on,
  input             tracemem_tw,
  input             trc_on,
  input             trc_wrap,
  input             trigbrktype,
  input             trigger_state_1,
  input             dbrk_hit0_latch,
  input             dbrk_hit1_latch,
  input             dbrk_hit2_latch,
  input             dbrk_hit3_latch,
  input             jtag_state_rti,
  output reg [37:0] sr,
  output            tdo,
  output reg [1:0]  ir_out,
  output            jrst_n,
  output            st_ready_test_idle
);
  reg da1, da, mr1, mr;
  reg [2:0] DRsize;
  assign tdo = sr[0];
  assign jrst_n = reset_n;
  assign st_ready_test_idle = jtag_state_rti;

  always @(posedge tck or negedge reset_n) begin
    if (!reset_n) begin
      da1 <= 1'b0; da <= 1'b0; mr1 <= 1'b0; mr <= 1'b0; ir_out <= 2'b00;
    end else begin
      da1 <= debugack; da <= da1;
      mr1 <= monitor_ready; mr <= mr1;
      ir_out <= {da, mr};
    end
  end

  always @(posedge tck) begin
    if (vs_cdr) begin
      case (ir_in)
        2'd0: begin
          sr[35] <= da;
          sr[34] <= monitor_error;
          sr[33] <= resetlatch;
          sr[32:1] <= MonDReg;
          sr[0] <= mr;
        end
        2'd1: begin
          sr[37] <= tracemem_tw;
          sr[36] <= tracemem_on;
          sr[35:0] <= tracemem_trcdata;
        end
        2'd2: begin
          sr[37] <= trigger_state_1;
          sr[36] <= dbrk_hit3_latch;
          sr[35] <= dbrk_hit2_latch;
          sr[34] <= dbrk_hit1_latch;
          sr[33] <= dbrk_hit0_latch;
          sr[32:1] <= break_readreg;
          sr[0] <= trigbrktype;
        end
        default: begin
          sr[15:9] <= 7'd0;
          sr[8:2] <= trc_im_addr;
          sr[1] <= trc_wrap;
          sr[0] <= trc_on;
        end
      endcase
    end
    if (vs_sdr) begin
      case (DRsize)
        3'd0: sr <= {tdi, sr[37:2], tdi};
        3'd1: sr <= {tdi, sr[37:9], tdi, sr[7:1]};
        3'd2: sr <= {tdi, sr[37:17], tdi, sr[15:1]};
        3'd3: sr <= {tdi, sr[37:33], tdi, sr[31:1]};
        3'd4: sr <= {tdi, sr[37], tdi, sr[35:1]};
        3'd5: sr <= {tdi, sr[37:1]};
        default: sr <= {tdi, sr[37:2], tdi};
      endcase
    end
    if (vs_uir) begin
      case (ir_in)
        2'd0: DRsize <= 3'd4;
        2'd1: DRsize <= 3'd5;
        2'd2: DRsize <= 3'd5;
        default: DRsize <= 3'd2;
      endcase
    end
  end
endmodule
