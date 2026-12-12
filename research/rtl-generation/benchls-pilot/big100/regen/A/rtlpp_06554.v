module rtlpp_06554 (
    input  wire [3:0]  address,
    input  wire        chipselect,
    input  wire        clk,
    input  wire        reset_n,
    input  wire        write_n,
    input  wire [15:0] writedata,
    output wire        irq,
    output reg  [15:0] readdata
);
    reg [15:0] period0, period1, period2, period3;
    reg [3:0]  control;
    reg        force_reload;
    reg [63:0] counter;
    reg        running;
    reg        zero_d;
    reg        timeout_occurred;
    reg [63:0] snapshot;

    wire wr = chipselect & ~write_n;
    wire wr0 = wr & (address == 4'd0);
    wire wr1 = wr & (address == 4'd1);
    wire wr2 = wr & (address == 4'd2);
    wire wr3 = wr & (address == 4'd3);
    wire wr4 = wr & (address == 4'd4);
    wire wr5 = wr & (address == 4'd5);
    wire wrsnap = wr & (address >= 4'd6) & (address <= 4'd9);
    wire start = wr1 & writedata[2];
    wire stop_s = wr1 & writedata[3];
    wire [63:0] reload = {period3, period2, period1, period0};
    wire cz = (counter == 64'd0);
    wire stop_cond = stop_s | force_reload | (cz & ~control[1]);
    wire timeout_ev = cz & ~zero_d;

    assign irq = timeout_occurred & control[0];

    reg [15:0] rd;
    always @* begin
        case (address)
            4'd0: rd = {14'd0, running, timeout_occurred};
            4'd1: rd = {12'd0, control};
            4'd2: rd = period0;
            4'd3: rd = period1;
            4'd4: rd = period2;
            4'd5: rd = period3;
            4'd6: rd = snapshot[15:0];
            4'd7: rd = snapshot[31:16];
            4'd8: rd = snapshot[47:32];
            4'd9: rd = snapshot[63:48];
            default: rd = 16'd0;
        endcase
    end

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            period0 <= 16'hC34F; period1 <= 0; period2 <= 0; period3 <= 0;
            control <= 0; force_reload <= 0; counter <= 64'hC34F;
            running <= 0; zero_d <= 0; timeout_occurred <= 0; snapshot <= 0;
            readdata <= 0;
        end else begin
            if (wr2) period0 <= writedata;
            if (wr3) period1 <= writedata;
            if (wr4) period2 <= writedata;
            if (wr5) period3 <= writedata;
            if (wr1) control <= writedata[3:0];
            force_reload <= wr2 | wr3 | wr4 | wr5;
            if (running | force_reload) begin
                if (cz | force_reload) counter <= reload;
                else counter <= counter - 64'd1;
            end
            if (start) running <= 1'b1;
            else if (stop_cond) running <= 1'b0;
            zero_d <= cz;
            if (wr0) timeout_occurred <= 1'b0;
            else if (timeout_ev) timeout_occurred <= 1'b1;
            if (wrsnap) snapshot <= counter;
            readdata <= rd;
        end
    end
endmodule
