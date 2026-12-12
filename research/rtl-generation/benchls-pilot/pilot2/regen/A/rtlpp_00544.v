module rtlpp_00544 (
  input  wire [31:0] MonDReg,
  input  wire [31:0] break_readreg,
  input  wire        dbrk_hit0_latch,
  input  wire        dbrk_hit1_latch,
  input  wire        dbrk_hit2_latch,
  input  wire        dbrk_hit3_latch,
  input  wire        debugack,
  input  wire [1:0]  ir_in,
  input  wire        jtag_state_rti,
  input  wire        monitor_error,
  input  wire        monitor_ready,
  input  wire        reset_n,
  input  wire        resetlatch,
  input  wire        tck,
  input  wire        tdi,
  input  wire        tracemem_on,
  input  wire [35:0] tracemem_trcdata,
  input  wire        tracemem_tw,
  input  wire [6:0]  trc_im_addr,
  input  wire        trc_on,
  input  wire        trc_wrap,
  input  wire        trigbrktype,
  input  wire        trigger_state_1,
  input  wire        vs_cdr,
  input  wire        vs_sdr,
  input  wire        vs_uir,
  output reg  [1:0]  ir_out,
  output wire        jrst_n,
  output reg  [37:0] sr,
  output wire        st_ready_test_idle,
  output wire        tdo
);
  reg [1:0] dack_s, mrdy_s;
  reg [2:0] DRsize;
  wire debugack_sync = dack_s[1];
  wire monitor_ready_sync = mrdy_s[1];
  assign jrst_n = reset_n;
  assign st_ready_test_idle = jtag_state_rti;
  assign tdo = sr[0];

  always @(posedge tck or negedge reset_n) begin
    if (!reset_n) begin
      dack_s <= 2'b00; mrdy_s <= 2'b00; ir_out <= 2'b00;
    end else begin
      dack_s <= {dack_s[0], debugack};
      mrdy_s <= {mrdy_s[0], monitor_ready};
      ir_out <= {debugack_sync, monitor_ready_sync};
    end
  end

  reg [37:0] nsr;
  always @* begin
    nsr = sr;
    if (vs_cdr) begin
      case (ir_in)
        2'd0: begin
          nsr[35] = debugack_sync; nsr[34] = monitor_error; nsr[33] = resetlatch;
          nsr[32:1] = MonDReg; nsr[0] = monitor_ready_sync;
        end
        2'd1: begin
          nsr[35:0] = tracemem_trcdata; nsr[37] = tracemem_tw; nsr[36] = tracemem_on;
        end
        2'd2: begin
          nsr[37] = trigger_state_1; nsr[36] = dbrk_hit3_latch; nsr[35] = dbrk_hit2_latch;
          nsr[34] = dbrk_hit1_latch; nsr[33] = dbrk_hit0_latch; nsr[32:1] = break_readreg;
          nsr[0] = trigbrktype;
        end
        default: begin
          nsr[15:2] = {7'd0, trc_im_addr}; nsr[1] = trc_wrap; nsr[0] = trc_on;
        end
      endcase
    end
    if (vs_sdr) begin
      case (DRsize)
        3'd1: nsr = {tdi, sr[37:9], tdi, sr[7:1]};
        3'd2: nsr = {tdi, sr[37:17], tdi, sr[15:1]};
        3'd3: nsr = {tdi, sr[37:33], tdi, sr[31:1]};
        3'd4: nsr = {tdi, sr[37], tdi, sr[35:1]};
        3'd5: nsr = {tdi, sr[37:1]};
        default: nsr = {tdi, sr[37:2], tdi};
      endcase
    end
  end

  always @(posedge tck) begin
    sr <= nsr;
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
