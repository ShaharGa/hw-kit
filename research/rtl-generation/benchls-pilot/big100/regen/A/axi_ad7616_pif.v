module axi_ad7616_pif #(
  parameter UP_ADDRESS_WIDTH = 14
) (
  output wire        cs_n,
  output wire [15:0] db_o,
  input  wire [15:0] db_i,
  output wire        db_t,
  output wire        rd_n,
  output wire        wr_n,
  input  wire        end_of_conv,
  input  wire [4:0]  burst_length,
  output reg  [15:0] adc_data_0,
  output reg  [15:0] adc_data_1,
  output reg  [15:0] adc_data_2,
  output reg  [15:0] adc_data_3,
  output reg  [15:0] adc_data_4,
  output reg  [15:0] adc_data_5,
  output reg  [15:0] adc_data_6,
  output reg  [15:0] adc_data_7,
  output reg  [15:0] adc_data_8,
  output reg  [15:0] adc_data_9,
  output reg  [15:0] adc_data_10,
  output reg  [15:0] adc_data_11,
  output reg  [15:0] adc_data_12,
  output reg  [15:0] adc_data_13,
  output reg  [15:0] adc_data_14,
  output reg  [15:0] adc_data_15,
  output wire        adc_valid,
  input  wire        clk,
  input  wire        rstn,
  input  wire        rd_req,
  input  wire        wr_req,
  input  wire [15:0] wr_data,
  output reg  [15:0] rd_data,
  output reg         rd_valid
);
  localparam IDLE = 3'd0, CS_LOW = 3'd1, C0_LOW = 3'd2, C0_HIGH = 3'd3,
             C1_LOW = 3'd4, C1_HIGH = 3'd5, CS_HIGH = 3'd6;
  localparam [4:0] nr_rd_burst = 5'd16;

  reg [2:0] state = 3'd0;
  reg [2:0] next_state;
  reg [1:0] width_cnt = 2'd0;
  reg [4:0] burst_cnt = 5'd0;
  reg [4:0] ch_cnt = 5'd0;
  reg wr_req_d = 0, wr_edge = 0, wr_edge_d = 0;
  reg rd_req_d = 0, rd_edge = 0, rd_edge_d = 0;
  reg conv_d = 0;
  reg rd_valid_d = 0;
  reg adc_valid_s = 0;
  initial begin adc_data_0 = 0; adc_data_1 = 0; adc_data_2 = 0; adc_data_3 = 0; adc_data_4 = 0; adc_data_5 = 0; adc_data_6 = 0; adc_data_7 = 0; adc_data_8 = 0; adc_data_9 = 0; adc_data_10 = 0; adc_data_11 = 0; adc_data_12 = 0; adc_data_13 = 0; adc_data_14 = 0; adc_data_15 = 0; end

  wire rd_valid_s = ((state == C0_HIGH) || (state == C1_HIGH)) && (rd_edge_d || conv_d);
  wire new_data = rd_valid_s & ~rd_valid_d;

  always @(*) begin
    case (state)
      IDLE:    next_state = (end_of_conv | rd_req | wr_req) ? CS_LOW : IDLE;
      CS_LOW:  next_state = C0_LOW;
      C0_LOW:  next_state = (width_cnt == 2'd3) ? C0_HIGH : C0_LOW;
      C0_HIGH: next_state = (width_cnt == 2'd3) ? ((wr_edge_d | rd_edge_d) ? CS_HIGH : C1_LOW) : C0_HIGH;
      C1_LOW:  next_state = (width_cnt == 2'd3) ? C1_HIGH : C1_LOW;
      C1_HIGH: next_state = (width_cnt == 2'd3) ? CS_HIGH : C1_HIGH;
      CS_HIGH: next_state = ((burst_length == burst_cnt) || (ch_cnt == nr_rd_burst)) ? IDLE : C0_LOW;
      default: next_state = IDLE;
    endcase
  end

  always @(posedge clk) begin
    wr_req_d <= wr_req;
    wr_edge <= wr_req & ~wr_req_d;
    wr_edge_d <= wr_edge;
    rd_req_d <= rd_req;
    rd_edge <= rd_req & ~rd_req_d;
    rd_edge_d <= rd_edge;
    if (state == IDLE) conv_d <= end_of_conv;
    rd_valid_d <= rd_valid_s;
    rd_valid <= new_data;
    if (new_data) rd_data <= db_i;
    adc_valid_s <= (ch_cnt == 5'd16) ? rd_valid : 1'b0;
    if (new_data && conv_d) begin
      case (ch_cnt)
        5'd0: adc_data_0 <= rd_data;
        5'd1: adc_data_1 <= rd_data;
        5'd2: adc_data_2 <= rd_data;
        5'd3: adc_data_3 <= rd_data;
        5'd4: adc_data_4 <= rd_data;
        5'd5: adc_data_5 <= rd_data;
        5'd6: adc_data_6 <= rd_data;
        5'd7: adc_data_7 <= rd_data;
        5'd8: adc_data_8 <= rd_data;
        5'd9: adc_data_9 <= rd_data;
        5'd10: adc_data_10 <= rd_data;
        5'd11: adc_data_11 <= rd_data;
        5'd12: adc_data_12 <= rd_data;
        5'd13: adc_data_13 <= rd_data;
        5'd14: adc_data_14 <= rd_data;
        5'd15: adc_data_15 <= rd_data;
        default: ;
      endcase
    end
  end

  always @(posedge clk) begin
    if (!rstn) begin
      state <= IDLE;
      width_cnt <= 2'd0;
      burst_cnt <= 5'd0;
      ch_cnt <= 5'd0;
    end else begin
      state <= next_state;
      if ((state == C0_LOW) || (state == C0_HIGH) || (state == C1_LOW) || (state == C1_HIGH))
        width_cnt <= width_cnt + 2'd1;
      else
        width_cnt <= 2'd0;
      if (state == CS_HIGH) burst_cnt <= burst_cnt + 5'd1;
      else if (state == IDLE) burst_cnt <= 5'd0;
      if (new_data && conv_d) ch_cnt <= ch_cnt + 5'd1;
      else if (ch_cnt == 5'd16) ch_cnt <= 5'd0;
    end
  end

  assign adc_valid = adc_valid_s;
  assign db_o = wr_data;
  assign db_t = ~wr_edge_d;
  assign cs_n = (state == IDLE);
  assign rd_n = ~((state == C1_LOW) || ((state == C0_LOW) && (conv_d || rd_edge_d)));
  assign wr_n = ~((state == C0_LOW) && wr_edge_d);
endmodule
