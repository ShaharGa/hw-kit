module origen_076247 #(
  parameter [6:0] control_start_word = 7'b1010101
) (
  input nRESET,
  input CLK,
  input MODE_CAMERA,
  input [31:0] GAIN_IN,
  input [31:0] INTEGRATION_TIME_IN,
  input [31:0] ZOOM_IN,
  inout STEREO_SDA,
  inout STEREO_SCL,
  output reg [31:0] GAIN_OUT,
  output reg [31:0] INTEGRATION_TIME_OUT,
  output reg [31:0] ZOOM_OUT
);
  localparam PAUSE = 2'd0, TX = 2'd1, RX = 2'd2;
  reg [1:0] state;
  reg [71:0] packet;
  reg [6:0] bit_cnt;
  reg [5:0] pause_cnt;
  reg sda_o, scl_o, sda_oe, scl_oe;

  assign STEREO_SDA = sda_oe ? sda_o : 1'bz;
  assign STEREO_SCL = scl_oe ? scl_o : 1'bz;

  always @(posedge CLK or negedge nRESET) begin
    if (!nRESET) begin
      state <= PAUSE;
      bit_cnt <= 7'd0;
      pause_cnt <= 6'd0;
      sda_o <= 1'b1;
      scl_o <= 1'b1;
      sda_oe <= 1'b0;
      scl_oe <= 1'b0;
      GAIN_OUT <= 32'd0;
      INTEGRATION_TIME_OUT <= 32'd0;
      ZOOM_OUT <= 32'd0;
    end else begin
      case (state)
        PAUSE: begin
          if (pause_cnt == 6'd49) begin
            pause_cnt <= 6'd0;
            if (MODE_CAMERA) state <= RX;
            else begin
              state <= TX;
              packet <= {ZOOM_IN[30:0], INTEGRATION_TIME_IN, GAIN_IN[0], control_start_word, 1'b0};
              sda_oe <= 1'b1;
              scl_oe <= 1'b1;
            end
          end else
            pause_cnt <= pause_cnt + 6'd1;
        end
        TX: begin
          if (bit_cnt == 7'd71) begin
            bit_cnt <= 7'd0;
            state <= PAUSE;
            sda_o <= 1'b1;
            scl_o <= 1'b1;
          end else begin
            sda_o <= packet[7'd71 - bit_cnt];
            scl_o <= ~scl_o;
            if (scl_o) bit_cnt <= bit_cnt + 7'd1;
          end
        end
        RX: begin
          if (bit_cnt == 7'd71) begin
            bit_cnt <= 7'd0;
            state <= PAUSE;
            if (packet[70:64] == control_start_word) begin
              GAIN_OUT <= {31'd0, packet[63]};
              INTEGRATION_TIME_OUT <= packet[62:31];
              ZOOM_OUT <= {1'b0, packet[30:0]};
            end
          end else if (STEREO_SCL == 1'b0) begin
            packet <= {packet[70:0], STEREO_SDA};
            bit_cnt <= bit_cnt + 7'd1;
          end
        end
        default: ;
      endcase
    end
  end
endmodule
