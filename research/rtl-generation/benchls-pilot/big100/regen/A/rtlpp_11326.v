module rtlpp_11326 (
    input  wire [31:0] MonDReg,
    input  wire [31:0] break_readreg,
    input  wire        clk,
    input  wire        dbrk_hit0_latch,
    input  wire        dbrk_hit1_latch,
    input  wire        dbrk_hit2_latch,
    input  wire        dbrk_hit3_latch,
    input  wire        debugack,
    input  wire        monitor_error,
    input  wire        monitor_ready,
    input  wire        reset_n,
    input  wire        resetlatch,
    input  wire        tracemem_on,
    input  wire [35:0] tracemem_trcdata,
    input  wire        tracemem_tw,
    input  wire [6:0]  trc_im_addr,
    input  wire        trc_on,
    input  wire        trc_wrap,
    input  wire        trigbrktype,
    input  wire        trigger_state_1,
    output wire [37:0] jdo,
    output wire        jrst_n,
    output wire        st_ready_test_idle,
    output wire        take_action_break_a,
    output wire        take_action_break_b,
    output wire        take_action_break_c,
    output wire        take_action_ocimem_a,
    output wire        take_action_ocimem_b,
    output wire        take_action_tracectrl,
    output wire        take_no_action_break_a,
    output wire        take_no_action_break_b,
    output wire        take_no_action_break_c,
    output wire        take_no_action_ocimem_a
);

wire [63:0] cat = {MonDReg, break_readreg};
assign jdo = cat[37:0];
assign jrst_n = reset_n & ~resetlatch;
assign st_ready_test_idle = monitor_ready & ~monitor_error;
assign take_action_break_a   = debugack & tracemem_on;
assign take_action_break_b   = debugack & tracemem_tw;
assign take_action_break_c   = debugack & trc_on;
assign take_action_ocimem_a  = debugack & trc_wrap;
assign take_action_ocimem_b  = debugack & trigbrktype;
assign take_action_tracectrl = debugack & trigger_state_1;
assign take_no_action_break_a  = ~debugack & tracemem_on;
assign take_no_action_break_b  = ~debugack & tracemem_tw;
assign take_no_action_break_c  = ~debugack & trc_on;
assign take_no_action_ocimem_a = ~debugack & trc_wrap;

endmodule
