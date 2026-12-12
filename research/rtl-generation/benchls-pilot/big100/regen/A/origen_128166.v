module origen_128166 #(
  parameter WIDTH = 32,
  parameter DEPTH = 19
) (
  input  wire        clk,
  input  wire        rst,
  input  wire [31:0] RAM_D_pi,
  output reg  [31:0] RAM_D_po,
  output reg         RAM_D_poe,
  output reg  [18:0] RAM_A,
  output reg         RAM_WEn,
  output reg         RAM_CENn,
  output reg         RAM_LDn,
  output reg         RAM_OEn,
  output reg         RAM_CE1n,
  output reg         correct
);
  reg [18:0] wcnt, rcnt;
  reg enable, write_cycle, read_cycle, enable_reads;
  reg [31:0] C0, C1, C2;
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      wcnt <= 19'd0; rcnt <= 19'd0; C0 <= 32'd0; C1 <= 32'd0; C2 <= 32'd0;
      RAM_D_po <= 32'd0; RAM_A <= 19'd0; RAM_D_poe <= 1'b0;
      enable <= 1'b0; read_cycle <= 1'b0; enable_reads <= 1'b0;
      write_cycle <= 1'b1; correct <= 1'b1; RAM_WEn <= 1'b1; RAM_CENn <= 1'b1;
      RAM_LDn <= 1'b1; RAM_OEn <= 1'b1; RAM_CE1n <= 1'b1;
    end else if (!enable) begin
      enable <= 1'b1;
    end else begin
      if (write_cycle) begin
        wcnt <= wcnt + 19'd1;
        RAM_A <= wcnt;
        RAM_D_po <= {14'd0, wcnt[17:0]};
        RAM_D_poe <= 1'b1; RAM_WEn <= 1'b0; RAM_CENn <= 1'b0; RAM_LDn <= 1'b0;
        RAM_OEn <= 1'b1; RAM_CE1n <= 1'b0;
        write_cycle <= 1'b0; read_cycle <= 1'b1;
      end else if (read_cycle) begin
        if (enable_reads) begin
          rcnt <= rcnt + 19'd1;
          RAM_A <= rcnt;
          RAM_D_poe <= 1'b0; RAM_WEn <= 1'b1; RAM_CENn <= 1'b0; RAM_LDn <= 1'b1;
          RAM_OEn <= 1'b0; RAM_CE1n <= 1'b0;
          C0 <= {14'd0, rcnt[17:0]}; C1 <= C0; C2 <= C1;
          if (!RAM_OEn && !RAM_CENn && (RAM_D_pi != C2)) correct <= 1'b0;
        end
        write_cycle <= 1'b1; read_cycle <= 1'b0;
      end
      if (wcnt[3:0] == 4'hF) enable_reads <= 1'b1;
    end
  end
endmodule
