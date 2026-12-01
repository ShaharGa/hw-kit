// req_cov_pkg — functional coverage by spec requirement (REQ).
//
// Answers "was every feature in the spec tested?" at run time:
//   - every REQ in the spec is loaded (req_trace.py --emit-reqs), so a REQ that
//     nothing touched shows up as UNTESTED instead of being invisible;
//   - checks report each evaluation per REQ (check()), coverage items report
//     hits per REQ (hit() / cov_pct()); a REQ is TESTED when at least one of its
//     checks ran with no failure and all its items reached their goal;
//   - FSM state/arc coverage (fsm_cov bind module) is recorded as a separate,
//     structural kind and never counts toward a REQ.
// Plain SystemVerilog, no UVM: works in a UVM env, in a plain SV testbench,
// and Verilator. Each run writes one result file; cov_report.py merges the seeds.
`ifndef REQ_COV_PKG_SV
`define REQ_COV_PKG_SV

package req_cov_pkg;

  // Default for fsm_cov's state_e parameter (lets fsm_cov elaborate standalone).
  typedef enum logic [0:0] {
    FSM_DEFAULT_S0,
    FSM_DEFAULT_S1
  } fsm_default_e;

  typedef enum int {
    KIND_FUNC,
    KIND_FSM_STATE,
    KIND_FSM_ARC
  } kind_e;

  class req_item;
    string       req;
    string       name;
    kind_e       kind;
    int unsigned goal;
    int unsigned hits;
  endclass

  class req_cov_db;
    local static req_cov_db m_inst;
    string       req_ids[$];            // spec order
    string       req_method[string];    // SIM / SVA / FORMAL / INSPECTION / BUILD / WAIVED
    int unsigned n_check[string];       // checks evaluated, per REQ
    int unsigned n_fail[string];        // failed checks, per REQ
    req_item     items[string];         // key "<req>|<name>"
    string       item_order[$];

    static function req_cov_db get();
      if (m_inst == null)
        m_inst = new();
      return m_inst;
    endfunction

    // Spec REQ list: lines "REQ-<BLK>-NNN <METHOD>" from req_trace.py --emit-reqs.
    function void load_reqs(string path);
      int    fd;
      int    n;
      string id;
      string method;
      fd = $fopen(path, "r");
      if (fd == 0) begin
        $display("REQ_COV_ERROR cannot open REQ list %s", path);
        return;
      end
      while (!$feof(fd)) begin
        n = $fscanf(fd, "%s %s\n", id, method);
        if (n == 2)
          add_req(id, method);
      end
      $fclose(fd);
    endfunction

    function void add_req(string id, string method = "SIM");
      if (!req_method.exists(id))
        req_ids.push_back(id);
      req_method[id] = method;
    endfunction

    // Declare a coverage item that proves part of a REQ was exercised.
    function void cover_item(string req, string name, int unsigned goal = 1, kind_e kind = KIND_FUNC);
      string   key;
      req_item it;
      key = {req, "|", name};
      if (items.exists(key)) begin
        items[key].goal = goal;
        return;
      end
      it      = new();
      it.req  = req;
      it.name = name;
      it.kind = kind;
      it.goal = goal;
      it.hits = 0;
      items[key] = it;
      item_order.push_back(key);
      if (kind == KIND_FUNC && !req_method.exists(req))
        add_req(req, "UNLISTED");
    endfunction

    // Count one hit of an item (declares it with goal 1 if needed).
    function void hit(string req, string name, int unsigned n = 1);
      string key;
      key = {req, "|", name};
      if (!items.exists(key))
        cover_item(req, name);
      items[key].hits += n;
    endfunction

    // Bridge for covergroups: report a coverpoint/cross percentage (goal 100).
    function void cov_pct(string req, string name, real pct);
      string key;
      key = {req, "|", name};
      if (!items.exists(key))
        cover_item(req, name, 100);
      items[key].hits = int'(pct);
    endfunction

    // Every check calls this when it is evaluated, pass or fail.
    function void check(string req, bit pass);
      if (!req_method.exists(req))
        add_req(req, "UNLISTED");
      if (!n_check.exists(req))
        n_check[req] = 0;
      if (!n_fail.exists(req))
        n_fail[req] = 0;
      n_check[req] += 1;
      if (!pass)
        n_fail[req] += 1;
    endfunction

    // ---- FSM coverage (structural; fed by fsm_cov) ----
    function void fsm_declare_state(string fsm, string st);
      cover_item({"FSM:", fsm}, {"S:", st}, 1, KIND_FSM_STATE);
    endfunction

    function void fsm_declare_arc(string fsm, string from_st, string to_st);
      cover_item({"FSM:", fsm}, {"A:", from_st, ">", to_st}, 1, KIND_FSM_ARC);
    endfunction

    // An arc that was taken but not declared is recorded with goal 0, so the
    // report can flag it (the MAS FSM table is missing an arc, or the RTL is wrong).
    function void fsm_state(string fsm, string st);
      hit({"FSM:", fsm}, {"S:", st});
    endfunction

    function void fsm_arc(string fsm, string from_st, string to_st);
      string key;
      key = {"FSM:", fsm, "|A:", from_st, ">", to_st};
      if (!items.exists(key))
        cover_item({"FSM:", fsm}, {"A:", from_st, ">", to_st}, 0, KIND_FSM_ARC);
      items[key].hits += 1;
    endfunction

    // ---- results ----
    function string status(string req);
      bit      items_ok;
      req_item it;
      if (req_method[req] == "INSPECTION" || req_method[req] == "BUILD" || req_method[req] == "WAIVED")
        return req_method[req];
      items_ok = 1;
      foreach (item_order[i]) begin
        it = items[item_order[i]];
        if (it.req == req && it.hits < it.goal)
          items_ok = 0;
      end
      if (!n_check.exists(req) || n_check[req] == 0)
        return "UNTESTED";
      if (n_fail[req] != 0)
        return "FAILING";
      if (!items_ok)
        return "PARTIAL";
      return "TESTED";
    endfunction

    // Write the per-run result file and print a one-line summary.
    // Returns the number of REQs that are not TESTED (exempt ones excluded).
    function int unsigned report(string path, string run_id = "");
      int          fd;
      int unsigned n_tested;
      int unsigned n_open;
      int unsigned n_exempt;
      string       st;
      string       kname;
      req_item     it;
      n_tested = 0;
      n_open   = 0;
      n_exempt = 0;
      fd = $fopen(path, "w");
      if (fd == 0) begin
        $display("REQ_COV_ERROR cannot write %s", path);
        return 0;
      end
      $fdisplay(fd, "RUN %s", (run_id == "") ? "-" : run_id);
      foreach (req_ids[i]) begin
        st = status(req_ids[i]);
        $fdisplay(fd, "REQ %s %s %0d %0d", req_ids[i], req_method[req_ids[i]],
                  n_check.exists(req_ids[i]) ? n_check[req_ids[i]] : 0,
                  n_fail.exists(req_ids[i]) ? n_fail[req_ids[i]] : 0);
        if (st == "TESTED")
          n_tested++;
        else if (st == "INSPECTION" || st == "BUILD" || st == "WAIVED")
          n_exempt++;
        else
          n_open++;
      end
      foreach (item_order[i]) begin
        it = items[item_order[i]];
        case (it.kind)
          KIND_FSM_STATE: begin
            kname = "FSM_STATE";
          end
          KIND_FSM_ARC: begin
            kname = "FSM_ARC";
          end
          default: begin
            kname = "FUNC";
          end
        endcase
        $fdisplay(fd, "ITEM %s %s %s %0d %0d", it.req, it.name, kname, it.hits, it.goal);
      end
      $fclose(fd);
      $display("REQ_COV: %0d REQs, %0d tested in this run, %0d open, %0d exempt -> %s",
               req_ids.size(), n_tested, n_open, n_exempt, path);
      return n_open;
    endfunction
  endclass

endpackage

`endif
