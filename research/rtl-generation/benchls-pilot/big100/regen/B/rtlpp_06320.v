module rtlpp_06320 #(
    parameter BURST_ENABLE = 1,
    parameter BURST_COUNT_WIDTH = 3,
    parameter WORD_SIZE = 4,
    parameter WORD_SIZE_LOG2 = 2,
    parameter ADDRESS_WIDTH = 32,
    parameter LENGTH_WIDTH = 32,
    parameter WRITE_FIFO_USED_WIDTH = 5,
    parameter BURST_WRAPPING_SUPPORT = 1
) (
    input  wire        clk,
    input  wire        reset,
    input  wire        sw_reset,
    input  wire        sw_stop,
    input  wire [31:0] length,
    input  wire        eop_enabled,
    input  wire        eop,
    input  wire        ready,
    input  wire        valid,
    input  wire        early_termination,
    input  wire [31:0] address_in,
    input  wire        write_in,
    input  wire [2:0]  max_burst_count,
    input  wire [5:0]  write_fifo_used,
    input  wire        waitrequest,
    input  wire        short_first_access_enable,
    input  wire        short_last_access_enable,
    input  wire        short_first_and_last_access_enable,
    output wire [31:0] address_out,
    output wire        write_out,
    output wire [2:0]  burst_count,
    output wire        stall,
    output wire        reset_taken,
    output wire        stopped
);

reg pc;
reg [31:0] addr_d1;
reg [2:0] bc, ibc_d1;

wire [31:0] MBC = {29'd0, max_burst_count};
wire [31:0] FU = {26'd0, write_fifo_used};
wire [31:0] L = {2'd0, length[31:2]};
wire idle = (bc == 3'd0);
wire [31:0] off = {30'd0, address_in[3:2]};
wire [31:0] mbcm1 = MBC - 32'd1;
wire b1 = short_first_access_enable | short_last_access_enable | short_first_and_last_access_enable |
          early_termination | (idle & (off != 32'd0)) | (~idle & (off != mbcm1));
wire sl_en = (L < MBC) & ~eop_enabled & ~b1;
wire set_en = (L < MBC) & eop_enabled & ~b1;
wire sp_en = ~set_en & eop_enabled & pc & (FU < MBC) & ~b1;
wire [31:0] slb = {30'd0, L[1:0]};
wire [31:0] spb = {30'd0, FU[1:0]};
wire rdy_idle = b1 | ((FU >= slb) & (sl_en | set_en)) | ((FU >= spb) & sp_en) | (FU >= MBC);
wire [33:0] mbc4 = {MBC, 2'b00};
wire rdy_quick = ({2'b00, length} >= mbc4) & ~b1 &
                 (((FU > slb) & (sl_en | set_en)) | ((FU > spb) & sp_en) | (FU > MBC));
wire bb_idle = write_in & idle & rdy_idle;
wire bb_quick = write_in & (bc == 3'd1) & ~waitrequest & rdy_quick;
wire bb = bb_idle | bb_quick;
wire dec = ~idle & ~waitrequest;

reg [2:0] ibc;
always @* begin
    case ({sp_en, set_en, sl_en, b1})
    4'b0001: ibc = 3'd1;
    4'b0010: ibc = slb[2:0];
    4'b0100: ibc = slb[2:0];
    4'b1000: ibc = spb[2:0];
    default: ibc = max_burst_count;
    endcase
end

assign address_out = addr_d1;
assign write_out = (bc != 3'd0);
assign burst_count = ibc_d1;
assign stall = (bc == 3'd0);
assign reset_taken = sw_reset & (bc == 3'd0);
assign stopped = sw_stop & (bc == 3'd0);

always @(posedge clk or posedge reset) begin
    if (reset) begin
        pc <= 1'b0; addr_d1 <= 32'd0; bc <= 3'd0; ibc_d1 <= 3'd0;
    end else begin
        if (pc & (write_fifo_used == 6'd0)) pc <= 1'b0;
        else if (eop & ready & valid) pc <= 1'b1;
        if (bb) begin
            addr_d1 <= bb_quick ? address_in + 32'd4 : address_in;
            ibc_d1 <= ibc;
        end
        if (bb & ~sw_reset & ~sw_stop) bc <= ibc;
        else if (dec) bc <= bc - 3'd1;
    end
end

endmodule
