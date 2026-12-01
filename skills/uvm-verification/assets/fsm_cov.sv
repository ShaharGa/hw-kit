// fsm_cov — FSM state and transition coverage, bound onto an RTL FSM.
//
// Structural (code) coverage: it measures whether the FSM visited every state
// and every declared arc, not whether a spec feature works. It feeds
// req_cov_pkg as kind FSM_STATE / FSM_ARC, reported apart from REQ coverage.
// Works in simulators without native FSM coverage (e.g. verilator) and gives the
// same numbers everywhere. Arcs taken but not listed in ARCS are reported as
// "undeclared" — either the MAS FSM table is incomplete or the RTL is wrong.
//
//   bind ctrl_fsm fsm_cov #(
//     .state_e(ctrl_pkg::state_e),
//     .FSM    ("ctrl_fsm"),
//     .ARCS   ("IDLE>RUN,RUN>DONE,RUN>IDLE,DONE>IDLE")   // from the MAS FSM table
//   ) u_fsm_cov (
//     .clk  (clk),
//     .rst_n(rst_n),
//     .state(state_q)
//   );
module fsm_cov #(
  parameter type   state_e = req_cov_pkg::fsm_default_e,  // the FSM's enum type (must be an enum)
  parameter string FSM     = "fsm",
  parameter string ARCS    = ""             // "FROM>TO,FROM>TO,..." (self-loops not listed)
) (
  input logic   clk,
  input logic   rst_n,
  input state_e state
);
  import req_cov_pkg::*;

  state_e prev;
  logic   prev_valid;

  // Declare every enum state and every listed arc at time 0.
  initial begin : declare
    req_cov_db db;
    state_e    s;
    string     from_st;
    string     to_st;
    string     tok;
    int        gt;
    db = req_cov_db::get();
    s  = s.first();
    for (int i = 0; i < s.num(); i++) begin
      db.fsm_declare_state(FSM, s.name());
      s = s.next();
    end
    tok = "";
    for (int i = 0; i <= ARCS.len(); i++) begin
      if (i == ARCS.len() || ARCS[i] == ",") begin
        gt = -1;
        for (int j = 0; j < tok.len(); j++) begin
          if (tok[j] == ">")
            gt = j;
        end
        if (gt > 0) begin
          from_st = tok.substr(0, gt - 1);
          to_st   = tok.substr(gt + 1, tok.len() - 1);
          db.fsm_declare_arc(FSM, from_st, to_st);
        end
        tok = "";
      end
      else if (ARCS[i] != " ") begin
        tok = {tok, string'(ARCS[i])};
      end
    end
  end

  // Sample on state entry (first cycle out of reset, then on every change).
  always @(posedge clk) begin : sample
    req_cov_db db;
    db = req_cov_db::get();
    if (!rst_n) begin
      prev_valid <= 1'b0;
    end
    else begin
      if (!prev_valid) begin
        db.fsm_state(FSM, state.name());
      end
      else if (state != prev) begin
        db.fsm_state(FSM, state.name());
        db.fsm_arc(FSM, prev.name(), state.name());
      end
      prev       <= state;
      prev_valid <= 1'b1;
    end
  end
endmodule
