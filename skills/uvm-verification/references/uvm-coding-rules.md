# UVM coding rules

1. Register everything with the factory (`` `uvm_component_utils ``/`` `uvm_object_utils ``); create with `type_id::create`. Never `new` a component.
2. `uvm_config_db` only for virtual interfaces and config objects, set in the test/top, got in `build_phase`. Fail with `` `uvm_fatal `` if a get fails.
3. One config object per agent (`is_active`, coverage enable, timing knobs).
4. Sample through a clocking block; drive pins with nonblocking assignments after a clocking event (no clocking *outputs* on signals the DUT also drives). No `#` delays in class code.
5. Monitors are passive, reconstruct transactions only from pins, and broadcast through `uvm_analysis_port`. Scoreboards and coverage subscribe — never reach into another component.
6. Stimulus lives in sequences, not in tests or drivers. Tests choose sequences and configuration; virtual sequences coordinate agents.
7. Objections only in tests / top-level virtual sequences, with a drain time.
8. Implement `do_copy`, `do_compare`, `convert2string` on items (prefer over field macros for speed and control).
9. Constraints: keep them `soft` where tests are expected to override; name constraint blocks so tests can disable them.
10. Scoreboard: in-order compare with queues, or out-of-order by key (ID/address). Check at end-of-test that all queues are empty (`check_phase`).
11. Messages: `` `uvm_info `` with an ID and verbosity; errors via `` `uvm_error ``. Set `+UVM_MAX_QUIT_COUNT`.
12. Reset-aware: monitors and scoreboards flush on reset; drivers return idle.
13. Conditionals are never one line: the body of every `if`, `else`, `for`, `foreach`, `while`, `repeat`, and `case` item starts on the next line — `if (!ok)` then `` `uvm_fatal(...) `` on its own line (same rule as RTL, checked by `rtl_style_check.py`).
