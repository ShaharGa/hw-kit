module origen_076247 (
  input CLK,
  input nRESET,
  inout STEREO_SDA,
  inout STEREO_SCL,
  input MODE_CAMERA,
  input [31:0] GAIN_IN,
  input [31:0] INTEGRATION_TIME_IN,
  input [31:0] ZOOM_IN,
  output reg [31:0] GAIN_OUT,
  output reg [31:0] INTEGRATION_TIME_OUT,
  output reg [31:0] ZOOM_OUT
);
  localparam [6:0] W = 7'b1010101;
  reg [1:0] state;
  reg [6:0] bc;
  reg [5:0] pc;
  reg sda_out, scl_out, sda_oe, scl_oe;
  reg [71:0] dp;

  assign STEREO_SDA = sda_oe ? sda_out : 1'bz;
  assign STEREO_SCL = scl_oe ? scl_out : 1'bz;

  wire [71:0] packet = {ZOOM_IN[30:0], INTEGRATION_TIME_IN, GAIN_IN[0], W, 1'b0};
  wire [6:0] tx_idx = 7'd71 - bc;

  always @(posedge CLK or negedge nRESET) begin
    if (!nRESET) begin
      state <= 2'd0;
      bc <= 7'd0;
      pc <= 6'd0;
      sda_out <= 1'b1;
      scl_out <= 1'b1;
      sda_oe <= 1'b0;
      scl_oe <= 1'b0;
      GAIN_OUT <= 32'd0;
      INTEGRATION_TIME_OUT <= 32'd0;
      ZOOM_OUT <= 32'd0;
    end else begin
      case (state)
        2'd0: begin
          if (pc != 6'd49) pc <= pc + 6'd1;
          else begin
            pc <= 6'd0;
            if (MODE_CAMERA) state <= 2'd2;
            else begin
              state <= 2'd1;
              sda_oe <= 1'b1;
              scl_oe <= 1'b1;
            end
          end
        end
        2'd1: begin
          if (bc == 7'd71) begin
            bc <= 7'd0;
            state <= 2'd0;
            sda_out <= 1'b1;
            scl_out <= 1'b1;
          end else begin
            sda_out <= dp[tx_idx];
            scl_out <= ~scl_out;
            if (scl_out) bc <= bc + 7'd1;
          end
        end
        2'd2: begin
          if (bc == 7'd71) begin
            bc <= 7'd0;
            state <= 2'd0;
            if (dp[70:64] == W) begin
              GAIN_OUT <= {31'd0, dp[63]};
              INTEGRATION_TIME_OUT <= dp[62:31];
              ZOOM_OUT <= {1'b0, dp[30:0]};
            end
          end else if (!STEREO_SCL) begin
            bc <= bc + 7'd1;
          end
        end
        default: ;
      endcase
    end
  end

  // dp has no reset
  always @(posedge CLK) begin
    if (state == 2'd0 && pc == 6'd49 && !MODE_CAMERA)
      dp <= packet;
    else if (state == 2'd2 && bc != 7'd71 && !STEREO_SCL)
      dp <= {dp[70:0], STEREO_SDA};
  end
endmodule
