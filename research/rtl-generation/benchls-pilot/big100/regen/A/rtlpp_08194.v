module rtlpp_08194 (
    input  wire [3:0]  address,
    input  wire        chipselect,
    input  wire        clk,
    input  wire        reset_n,
    input  wire        write_n,
    input  wire [15:0] writedata,
    output wire        irq,
    output reg  [15:0] readdata
);

wire wr = chipselect & ~write_n;
wire wr0 = wr & (address == 4'd0);
wire wr1 = wr & (address == 4'd1);
wire wr2 = wr & (address == 4'd2);
wire wr3 = wr & (address == 4'd3);
wire wr4 = wr & (address == 4'd4);
wire wr5 = wr & (address == 4'd5);
wire snap_wr = wr & ((address == 4'd6) | (address == 4'd7) | (address == 4'd8) | (address == 4'd9));
wire start_cmd = wr1 & writedata[2];
wire stop_cmd = wr1 & writedata[3];

reg [15:0] p0, p1, p2, p3;
reg force_reload;
reg [3:0] control;
reg [63:0] counter;
reg running;
reg zero_d;
reg timeout;
reg [63:0] snap;

wire [63:0] load_val = {p3, p2, p1, p0};
wire cnt_zero = (counter == 64'd0);
wire timeout_event = cnt_zero & ~zero_d;

assign irq = timeout & control[0];

reg [15:0] read_mux;
always @* begin
    case (address)
        4'd0: read_mux = {14'd0, running, timeout};
        4'd1: read_mux = {12'd0, control};
        4'd2: read_mux = p0;
        4'd3: read_mux = p1;
        4'd4: read_mux = p2;
        4'd5: read_mux = p3;
        4'd6: read_mux = snap[15:0];
        4'd7: read_mux = snap[31:16];
        4'd8: read_mux = snap[47:32];
        4'd9: read_mux = snap[63:48];
        default: read_mux = 16'd0;
    endcase
end

always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
        p0 <= 16'hc34f;
        p1 <= 16'd0;
        p2 <= 16'd0;
        p3 <= 16'd0;
        force_reload <= 1'b0;
        control <= 4'd0;
        counter <= 64'hc34f;
        running <= 1'b0;
        zero_d <= 1'b0;
        timeout <= 1'b0;
        snap <= 64'd0;
        readdata <= 16'd0;
    end else begin
        if (wr2) p0 <= writedata;
        if (wr3) p1 <= writedata;
        if (wr4) p2 <= writedata;
        if (wr5) p3 <= writedata;
        force_reload <= wr2 | wr3 | wr4 | wr5;
        if (wr1) control <= writedata[3:0];
        if (running | force_reload) begin
            if (cnt_zero | force_reload) counter <= load_val;
            else counter <= counter - 64'd1;
        end
        if (start_cmd) running <= 1'b1;
        else if (stop_cmd | force_reload | (cnt_zero & ~control[1])) running <= 1'b0;
        zero_d <= cnt_zero;
        if (wr0) timeout <= 1'b0;
        else if (timeout_event) timeout <= 1'b1;
        if (snap_wr) snap <= counter;
        readdata <= read_mux;
    end
end

endmodule
