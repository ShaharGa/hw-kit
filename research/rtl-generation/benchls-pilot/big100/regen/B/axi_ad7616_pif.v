module axi_ad7616_pif #(
  parameter UP_ADDRESS_WIDTH = 14
) (
  input             clk,
  input             rstn,
  output            cs_n,
  output     [15:0] db_o,
  input      [15:0] db_i,
  output            db_t,
  output            rd_n,
  output            wr_n,
  output reg [15:0] adc_data_0,
  output reg [15:0] adc_data_1,
  output reg [15:0] adc_data_2,
  output reg [15:0] adc_data_3,
  output reg [15:0] adc_data_4,
  output reg [15:0] adc_data_5,
  output reg [15:0] adc_data_6,
  output reg [15:0] adc_data_7,
  output reg [15:0] adc_data_8,
  output reg [15:0] adc_data_9,
  output reg [15:0] adc_data_10,
  output reg [15:0] adc_data_11,
  output reg [15:0] adc_data_12,
  output reg [15:0] adc_data_13,
  output reg [15:0] adc_data_14,
  output reg [15:0] adc_data_15,
  output            adc_valid,
  input             end_of_conv,
  input      [4:0]  burst_length,
  input             rd_req,
  input             wr_req,
  input      [15:0] wr_data,
  output reg [15:0] rd_data,
  output reg        rd_valid
);
  localparam IDLE = 3'd0, CS_LOW = 3'd1, C0L = 3'd2, C0H = 3'd3, C1L = 3'd4, C1H = 3'd5, CS_HIGH = 3'd6;
  reg [2:0] st;
  reg [1:0] wc;
  reg [4:0] bc, cc;
  reg wd, rdq, we, re, wed, red, cv, rvd, av;
  reg [2:0] nst;

  wire rvs = ((st == C0H) | (st == C1H)) & (red | cv);
  wire new_ = rvs & ~rvd;
  wire w3 = (wc == 2'd3);

  assign cs_n = (st == IDLE);
  assign db_o = wr_data;
  assign db_t = ~wed;
  assign rd_n = ~(((st == C0L) & (cv | red)) | (st == C1L));
  assign wr_n = ~((st == C0L) & wed);
  assign adc_valid = av;

  always @* begin
    case (st)
      IDLE:    nst = (end_of_conv | rd_req | wr_req) ? CS_LOW : IDLE;
      CS_LOW:  nst = C0L;
      C0L:     nst = w3 ? C0H : C0L;
      C0H:     nst = w3 ? ((wed | red) ? CS_HIGH : C1L) : C0H;
      C1L:     nst = w3 ? C1H : C1L;
      C1H:     nst = w3 ? CS_HIGH : C1H;
      CS_HIGH: nst = ((burst_length == bc) | (cc == 5'd16)) ? IDLE : C0L;
      default: nst = IDLE;
    endcase
  end

  always @(posedge clk) begin
    if (!rstn) begin
      st <= IDLE; wc <= 2'd0; bc <= 5'd0; cc <= 5'd0;
    end else begin
      st <= nst;
      wc <= ((st >= C0L) & (st <= C1H)) ? wc + 2'd1 : 2'd0;
      if (st == CS_HIGH) bc <= bc + 5'd1;
      else if (st == IDLE) bc <= 5'd0;
      if (new_ & cv) cc <= cc + 5'd1;
      else if (cc == 5'd16) cc <= 5'd0;
    end
    if (new_ & cv) begin
        if (cc == 5'd0) adc_data_0 <= rd_data;
        if (cc == 5'd1) adc_data_1 <= rd_data;
        if (cc == 5'd2) adc_data_2 <= rd_data;
        if (cc == 5'd3) adc_data_3 <= rd_data;
        if (cc == 5'd4) adc_data_4 <= rd_data;
        if (cc == 5'd5) adc_data_5 <= rd_data;
        if (cc == 5'd6) adc_data_6 <= rd_data;
        if (cc == 5'd7) adc_data_7 <= rd_data;
        if (cc == 5'd8) adc_data_8 <= rd_data;
        if (cc == 5'd9) adc_data_9 <= rd_data;
        if (cc == 5'd10) adc_data_10 <= rd_data;
        if (cc == 5'd11) adc_data_11 <= rd_data;
        if (cc == 5'd12) adc_data_12 <= rd_data;
        if (cc == 5'd13) adc_data_13 <= rd_data;
        if (cc == 5'd14) adc_data_14 <= rd_data;
        if (cc == 5'd15) adc_data_15 <= rd_data;
    end
    av <= (cc == 5'd16) & rd_valid;
    rd_valid <= new_;
    if (new_) rd_data <= db_i;
    rvd <= rvs;
    if (st == IDLE) cv <= end_of_conv;
    wed <= we; red <= re;
    we <= wr_req & ~wd; re <= rd_req & ~rdq;
    wd <= wr_req; rdq <= rd_req;
  end
endmodule
