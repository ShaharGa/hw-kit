module mg_10553 (
    output wire io_dram_data_valid_buf,
    output wire [31:0] io_dram_ecc_in_buf,
    output wire [255:0] io_dram_data_in_buf,
    output wire dram_io_cas_l_buf,
    output wire dram_io_channel_disabled_buf,
    output wire dram_io_cke_buf,
    output wire dram_io_clk_enable_buf,
    output wire dram_io_drive_data_buf,
    output wire dram_io_drive_enable_buf,
    output wire dram_io_pad_clk_inv_buf,
    output wire dram_io_pad_enable_buf,
    output wire dram_io_ras_l_buf,
    output wire dram_io_write_en_l_buf,
    output wire [14:0] dram_io_addr_buf,
    output wire [2:0] dram_io_bank_buf,
    output wire [3:0] dram_io_cs_l_buf,
    output wire [287:0] dram_io_data_out_buf,
    output wire [4:0] dram_io_ptr_clk_inv_buf,
    input  wire io_dram_data_valid,
    input  wire [31:0] io_dram_ecc_in,
    input  wire [255:0] io_dram_data_in,
    input  wire dram_io_cas_l,
    input  wire dram_io_channel_disabled,
    input  wire dram_io_cke,
    input  wire dram_io_clk_enable,
    input  wire dram_io_drive_data,
    input  wire dram_io_drive_enable,
    input  wire dram_io_pad_clk_inv,
    input  wire dram_io_pad_enable,
    input  wire dram_io_ras_l,
    input  wire dram_io_write_en_l,
    input  wire [14:0] dram_io_addr,
    input  wire [2:0] dram_io_bank,
    input  wire [3:0] dram_io_cs_l,
    input  wire [287:0] dram_io_data_out,
    input  wire [4:0] dram_io_ptr_clk_inv
);

assign io_dram_data_valid_buf = io_dram_data_valid;
assign io_dram_ecc_in_buf = io_dram_ecc_in;
assign io_dram_data_in_buf = io_dram_data_in;
assign dram_io_cas_l_buf = dram_io_cas_l;
assign dram_io_channel_disabled_buf = dram_io_channel_disabled;
assign dram_io_cke_buf = dram_io_cke;
assign dram_io_clk_enable_buf = dram_io_clk_enable;
assign dram_io_drive_data_buf = dram_io_drive_data;
assign dram_io_drive_enable_buf = dram_io_drive_enable;
assign dram_io_pad_clk_inv_buf = dram_io_pad_clk_inv;
assign dram_io_pad_enable_buf = dram_io_pad_enable;
assign dram_io_ras_l_buf = dram_io_ras_l;
assign dram_io_write_en_l_buf = dram_io_write_en_l;
assign dram_io_addr_buf = dram_io_addr;
assign dram_io_bank_buf = dram_io_bank;
assign dram_io_cs_l_buf = dram_io_cs_l;
assign dram_io_data_out_buf = dram_io_data_out;
assign dram_io_ptr_clk_inv_buf = dram_io_ptr_clk_inv;

endmodule
