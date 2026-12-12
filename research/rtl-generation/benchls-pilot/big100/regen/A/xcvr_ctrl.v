module xcvr_ctrl (
    input  wire        reconfig_clk,
    input  wire        reconfig_rst,
    input  wire        pll_locked_in,
    output wire [18:0] xcvr_reconfig_address,
    output wire        xcvr_reconfig_read,
    output wire        xcvr_reconfig_write,
    input  wire [7:0]  xcvr_reconfig_readdata,
    output wire [7:0]  xcvr_reconfig_writedata,
    input  wire        xcvr_reconfig_waitrequest
);

localparam [3:0] STATE_IDLE = 4'd0, STATE_LOAD_PMA_1 = 4'd1, STATE_LOAD_PMA_2 = 4'd2,
    STATE_INIT_ADAPT_1 = 4'd3, STATE_INIT_ADAPT_2 = 4'd4, STATE_INIT_ADAPT_3 = 4'd5,
    STATE_INIT_ADAPT_4 = 4'd6, STATE_CONT_ADAPT_1 = 4'd7, STATE_CONT_ADAPT_2 = 4'd8,
    STATE_CONT_ADAPT_3 = 4'd9, STATE_CONT_ADAPT_4 = 4'd10, STATE_DONE = 4'd11;

reg [3:0]  state_reg = 4'd0, state_next;
reg [18:0] addr_reg = 19'd0, addr_next;
reg        read_reg = 1'b0, read_next;
reg        write_reg = 1'b0, write_next;
reg [7:0]  wdata_reg = 8'd0, wdata_next;
reg [7:0]  rdata_reg = 8'd0, rdata_next;
reg        rvalid_reg = 1'b0, rvalid_next;
reg [15:0] delay_reg = 16'd0, delay_next;
reg        lock_1 = 1'b0, lock_2 = 1'b0, lock_3 = 1'b0;

assign xcvr_reconfig_address = addr_reg;
assign xcvr_reconfig_read = read_reg;
assign xcvr_reconfig_write = write_reg;
assign xcvr_reconfig_writedata = wdata_reg;

always @(posedge reconfig_clk) begin
    lock_1 <= pll_locked_in;
    lock_2 <= lock_1;
    lock_3 <= lock_2;
end

always @* begin
    state_next = state_reg;
    addr_next = addr_reg;
    wdata_next = wdata_reg;
    rdata_next = rdata_reg;
    rvalid_next = rvalid_reg;
    delay_next = delay_reg;
    read_next = 1'b0;
    write_next = 1'b0;

    if (read_reg || write_reg) begin
        if (xcvr_reconfig_waitrequest) begin
            read_next = read_reg;
            write_next = write_reg;
        end else begin
            read_next = 1'b0;
            write_next = 1'b0;
            if (read_reg) begin
                rdata_next = xcvr_reconfig_readdata;
                rvalid_next = 1'b1;
            end
        end
        state_next = state_reg;
    end else if (delay_reg != 16'd0) begin
        delay_next = delay_reg - 16'd1;
        state_next = state_reg;
    end else begin
        rvalid_next = 1'b0;
        case (state_reg)
            STATE_IDLE: begin
                if (lock_3) begin
                    delay_next = 16'hffff;
                    state_next = STATE_LOAD_PMA_1;
                end else begin
                    state_next = STATE_IDLE;
                end
            end
            STATE_LOAD_PMA_1: begin
                addr_next = 19'h40143; wdata_next = 8'h80; write_next = 1'b1;
                state_next = STATE_LOAD_PMA_2;
            end
            STATE_LOAD_PMA_2: begin
                if (rvalid_reg && rdata_reg[0]) begin
                    addr_next = 19'h200; wdata_next = 8'hd2; write_next = 1'b1;
                    state_next = STATE_INIT_ADAPT_1;
                end else begin
                    addr_next = 19'h40144; read_next = 1'b1;
                    state_next = STATE_LOAD_PMA_2;
                end
            end
            STATE_INIT_ADAPT_1: begin
                addr_next = 19'h201; wdata_next = 8'h02; write_next = 1'b1;
                state_next = STATE_INIT_ADAPT_2;
            end
            STATE_INIT_ADAPT_2: begin
                addr_next = 19'h202; wdata_next = 8'h01; write_next = 1'b1;
                state_next = STATE_INIT_ADAPT_3;
            end
            STATE_INIT_ADAPT_3: begin
                addr_next = 19'h203; wdata_next = 8'h96; write_next = 1'b1;
                state_next = STATE_INIT_ADAPT_4;
            end
            STATE_INIT_ADAPT_4: begin
                if (rvalid_reg && rdata_reg == 8'h80) begin
                    addr_next = 19'h200; wdata_next = 8'hf6; write_next = 1'b1;
                    state_next = STATE_CONT_ADAPT_1;
                end else begin
                    addr_next = 19'h207; read_next = 1'b1;
                    state_next = STATE_INIT_ADAPT_4;
                end
            end
            STATE_CONT_ADAPT_1: begin
                addr_next = 19'h201; wdata_next = 8'h01; write_next = 1'b1;
                state_next = STATE_CONT_ADAPT_2;
            end
            STATE_CONT_ADAPT_2: begin
                addr_next = 19'h202; wdata_next = 8'h03; write_next = 1'b1;
                state_next = STATE_CONT_ADAPT_3;
            end
            STATE_CONT_ADAPT_3: begin
                addr_next = 19'h203; wdata_next = 8'h96; write_next = 1'b1;
                state_next = STATE_CONT_ADAPT_4;
            end
            STATE_CONT_ADAPT_4: begin
                if (rvalid_reg && rdata_reg == 8'h80) begin
                    state_next = STATE_DONE;
                end else begin
                    addr_next = 19'h207; read_next = 1'b1;
                    state_next = STATE_CONT_ADAPT_4;
                end
            end
            STATE_DONE: state_next = STATE_DONE;
            default: state_next = STATE_IDLE;
        endcase
    end

    if (!lock_3) state_next = STATE_IDLE;
end

always @(posedge reconfig_clk) begin
    state_reg <= state_next;
    addr_reg <= addr_next;
    read_reg <= read_next;
    write_reg <= write_next;
    wdata_reg <= wdata_next;
    rdata_reg <= rdata_next;
    rvalid_reg <= rvalid_next;
    delay_reg <= delay_next;
    if (reconfig_rst) begin
        state_reg <= STATE_IDLE;
        read_reg <= 1'b0;
        write_reg <= 1'b0;
        rvalid_reg <= 1'b0;
        delay_reg <= 16'd0;
    end
end

endmodule
