#!/usr/bin/env python3
"""AI process-efficiency monitor for multi-agent runs.

Reads Claude Code agent transcripts (a workflow run directory with
journal.jsonl + agent-*.jsonl, or any directory of agent-*.jsonl files) and
reports, per agent, per phase, per block, and overall:

  time      wall-clock per agent, per phase, run span, parallelism achieved
  tokens    output, uncached input, cache write, cache read; startup overhead
            (context before the first action); peak context per agent
  tools     calls by tool, error rate, repeated identical commands (retry loops)
  context   largest tool results pulled into context ("context hogs")
  outcome   per agent result from journal.jsonl (status, seeds, bugs, findings)
  packets   agents that read docs outside their context packet (docs/*/packets/)

and flags inefficiencies against thresholds (see FLAGS below).

usage: ai_perf_monitor.py RUN_DIR [--md OUT.md] [--json OUT.json] [--top N]
       ai_perf_monitor.py RUN_DIR --watch SECONDS     (re-print until all agents finish)
"""
import collections
import datetime as dt
import glob
import json
import os
import re
import sys
import time

# Thresholds for efficiency flags — tune to taste
FLAGS = {
    "peak_context_tokens": 150_000,   # agent context grew past this → split the job / outline more
    "startup_share": 0.35,            # startup context / peak context → fixed overhead dominates
    "tool_error_rate": 0.20,          # >20 % failing tool calls → bad commands / wrong paths
    "repeat_command": 3,              # same Bash command run >= 3 times → retry loop
    "big_tool_result_chars": 40_000,  # one tool result this big → read less / use summaries
    "idle_parallelism": 0.5,          # achieved parallelism < 50 % of the cap → poor pipelining
}


def ts(s):
    return dt.datetime.fromisoformat(s.replace("Z", "+00:00")) if s else None


def text_len(content):
    if isinstance(content, str):
        return len(content)
    if isinstance(content, list):
        n = 0
        for c in content:
            if isinstance(c, dict):
                n += len(c.get("text", "") or "") + len(json.dumps(c.get("input", ""))) * 0
                if c.get("type") == "tool_result":
                    n += text_len(c.get("content"))
        return n
    return 0


def load_agent(path):
    a = {
        "id": os.path.basename(path)[6:-6], "label": "", "phase": "", "model": "",
        "first": None, "last": None, "turns": 0,
        "out": 0, "in": 0, "cache_w": 0, "cache_r": 0, "peak_ctx": 0, "startup_ctx": None,
        "tools": collections.Counter(), "tool_errors": 0, "tool_results": 0,
        "commands": collections.Counter(), "big_results": [],
        "packet_reads": set(), "doc_reads": set(),
    }
    meta = path[:-6] + ".meta.json"
    if os.path.exists(meta):
        m = json.load(open(meta))
        a["label"] = m.get("description", "")
        a["phase"] = m.get("workflowPhase", "")
        a["model"] = m.get("model", "")
    pending = {}
    for line in open(path, errors="replace"):
        try:
            d = json.loads(line)
        except ValueError:
            continue
        t = ts(d.get("timestamp"))
        if t:
            a["first"] = a["first"] or t
            a["last"] = t
        msg = d.get("message") or {}
        if d.get("type") == "assistant":
            u = msg.get("usage") or {}
            if u:
                a["turns"] += 1
                a["out"] += u.get("output_tokens", 0)
                a["in"] += u.get("input_tokens", 0)
                a["cache_w"] += u.get("cache_creation_input_tokens", 0)
                a["cache_r"] += u.get("cache_read_input_tokens", 0)
                ctx = (u.get("input_tokens", 0) + u.get("cache_creation_input_tokens", 0)
                       + u.get("cache_read_input_tokens", 0))
                a["peak_ctx"] = max(a["peak_ctx"], ctx)
                if a["startup_ctx"] is None:
                    a["startup_ctx"] = ctx
            for b in msg.get("content", []) or []:
                if isinstance(b, dict) and b.get("type") == "tool_use":
                    a["tools"][b["name"]] += 1
                    inp = b.get("input") or {}
                    cmd = inp.get("command") or inp.get("file_path") or inp.get("pattern") or ""
                    pending[b.get("id")] = (b["name"], cmd)
                    if b["name"] == "Bash" and cmd:
                        a["commands"][cmd.strip()[:2000]] += 1
                    paths = [cmd] if b["name"] == "Read" else \
                        re.findall(r"(?:cat|head|tail|sed -n [^ ]+|less)\s+([^\s;|&]+\.md)", cmd)
                    for pth in paths:
                        if "/packets/" in pth or pth.startswith("packets/"):
                            a["packet_reads"].add(pth)
                        elif re.search(r"(^|/)docs/", pth) and pth.endswith(".md"):
                            a["doc_reads"].add(pth)
        elif d.get("type") == "user":
            for b in msg.get("content", []) if isinstance(msg.get("content"), list) else []:
                if isinstance(b, dict) and b.get("type") == "tool_result":
                    a["tool_results"] += 1
                    if b.get("is_error"):
                        a["tool_errors"] += 1
                    n = text_len(b.get("content"))
                    name, cmd = pending.get(b.get("tool_use_id"), ("?", ""))
                    if n >= 5_000:
                        a["big_results"].append((n, name, cmd[:120]))
    return a


def load_journal(run_dir):
    res = {}
    p = os.path.join(run_dir, "journal.jsonl")
    if not os.path.exists(p):
        return res, False
    done_all = False
    for line in open(p):
        try:
            d = json.loads(line)
        except ValueError:
            continue
        aid = d.get("agentId")
        if d.get("type") == "started" and aid:
            res.setdefault(aid, {})["status"] = "running"
            res[aid]["label"] = d.get("label", "")
        elif aid:                                   # any non-start record ends the agent
            typ = d.get("type", "")
            failed = any(w in typ for w in ("fail", "error", "skip", "abort"))
            res.setdefault(aid, {})["status"] = "failed" if failed else "done"
            res[aid]["result"] = d.get("result", d.get("value", d.get("output")))
        if d.get("type") in ("workflow_completed", "completed_run", "finished_run", "done"):
            done_all = True
    return res, done_all


def outcome(result):
    """Pull the interesting numbers out of a structured agent result."""
    if not isinstance(result, dict):
        return ""
    keys = []
    for k in ("status", "seeds_passed", "seeds_run", "findings_fixed", "regression"):
        if k in result:
            keys.append(f"{k}={result[k]}")
    if isinstance(result.get("bugs_fixed"), list):
        keys.append(f"bugs_fixed={len(result['bugs_fixed'])}")
    if isinstance(result.get("findings"), list):
        f = result["findings"]
        keys.append(f"findings={len(f)} (confirmed {sum(1 for x in f if x.get('confirmed'))})")
    return ", ".join(str(k)[:60] for k in keys)


def fmt_t(sec):
    sec = int(sec)
    return f"{sec // 3600}h{sec % 3600 // 60:02d}m" if sec >= 3600 else f"{sec // 60}m{sec % 60:02d}s"


def k(n):
    return f"{n / 1000:.1f}k" if n < 1_000_000 else f"{n / 1e6:.2f}M"


def report(run_dir, top, cap):
    agents = [load_agent(p) for p in sorted(glob.glob(os.path.join(run_dir, "agent-*.jsonl")))]
    journal, _ = load_journal(run_dir)
    for a in agents:
        j = journal.get(a["id"], {})
        a["status"] = j.get("status", "unknown")
        a["outcome"] = outcome(j.get("result"))
        a["label"] = a["label"] or j.get("label", a["id"])
        a["block"] = a["label"].split(":", 1)[1] if ":" in a["label"] else "-"
        a["secs"] = (a["last"] - a["first"]).total_seconds() if a["first"] and a["last"] else 0
    agents = [a for a in agents if a["first"]]
    # an unfinished agent whose label was later restarted was stopped, not running
    for a in agents:
        if a["status"] in ("running", "unknown") and any(
                o is not a and o["label"] == a["label"] and o["first"] > a["first"] for o in agents):
            a["status"] = "stopped"
    newest = max(a["last"] for a in agents)
    for a in agents:   # no activity for 15 min while the run is still moving
        if a["status"] in ("running", "unknown") and (newest - a["last"]).total_seconds() > 900:
            a["status"] = "stopped"
    if not agents:
        return "no agent transcripts yet", {}
    start = min(a["first"] for a in agents)
    end = max(a["last"] for a in agents)
    span = max(1.0, (end - start).total_seconds())
    busy = sum(a["secs"] for a in agents)
    parallelism = busy / span
    L = []
    T = lambda key: sum(a[key] for a in agents)
    L.append(f"# AI process-efficiency report — {os.path.basename(os.path.normpath(run_dir))}")
    L.append("")
    running = sum(1 for a in agents if a["status"] == "running")
    L.append(f"Agents: {len(agents)} ({running} running) · span {fmt_t(span)} · agent-time {fmt_t(busy)} · "
             f"achieved parallelism {parallelism:.2f}" + (f" of cap {cap} ({parallelism / cap:.0%})" if cap else ""))
    L.append(f"Tokens: output {k(T('out'))} · uncached input {k(T('in'))} · cache write {k(T('cache_w'))} · "
             f"cache read {k(T('cache_r'))} · turns {T('turns')}")
    tool_total = sum(sum(a["tools"].values()) for a in agents)
    err_total = T("tool_errors")
    L.append(f"Tool calls: {tool_total} · errors {err_total} ({err_total / max(1, tool_total):.0%})")
    L.append("")

    # per agent
    L.append("## Per agent")
    L.append("| agent | phase | status | time | turns | out tok | peak ctx | startup ctx | tools (err) | outcome |")
    L.append("|---|---|---|---|---|---|---|---|---|---|")
    for a in sorted(agents, key=lambda x: x["first"]):
        L.append(f"| {a['label']} | {a['phase']} | {a['status']} | {fmt_t(a['secs'])} | {a['turns']} | "
                 f"{k(a['out'])} | {k(a['peak_ctx'])} | {k(a['startup_ctx'] or 0)} | "
                 f"{sum(a['tools'].values())} ({a['tool_errors']}) | {a['outcome']} |")
    L.append("")

    # per phase and per block
    for key, title in (("phase", "Per phase"), ("block", "Per block")):
        g = collections.defaultdict(list)
        for a in agents:
            g[a[key]].append(a)
        L.append(f"## {title}")
        L.append(f"| {key} | agents | agent-time | out tok | mean peak ctx | tool calls | tool err |")
        L.append("|---|---|---|---|---|---|---|")
        for name, xs in g.items():
            L.append(f"| {name} | {len(xs)} | {fmt_t(sum(x['secs'] for x in xs))} | {k(sum(x['out'] for x in xs))} | "
                     f"{k(sum(x['peak_ctx'] for x in xs) / len(xs))} | {sum(sum(x['tools'].values()) for x in xs)} | "
                     f"{sum(x['tool_errors'] for x in xs)} |")
        L.append("")

    # tools
    tools = collections.Counter()
    for a in agents:
        tools.update(a["tools"])
    L.append("## Tool mix")
    L.append(", ".join(f"{n} {c}" for n, c in tools.most_common()))
    L.append("")

    # context hogs
    hogs = sorted(((n, a["label"], name, cmd) for a in agents for n, name, cmd in a["big_results"]), reverse=True)
    L.append(f"## Largest tool results pulled into context (top {top})")
    for n, label, name, cmd in hogs[:top]:
        L.append(f"- {k(n / 4)} tok · {label} · {name} · `{cmd}`")
    if not hogs:
        L.append("- none ≥ 5k chars")
    L.append("")

    # flags
    flags = []
    for a in agents:
        if a["peak_ctx"] > FLAGS["peak_context_tokens"]:
            flags.append(f"{a['label']}: peak context {k(a['peak_ctx'])} — split the job or outline/summarize more")
        if a["startup_ctx"] and a["peak_ctx"] and a["turns"] > 3 and \
                a["startup_ctx"] / a["peak_ctx"] > FLAGS["startup_share"] and a["status"] != "running":
            flags.append(f"{a['label']}: startup context is {a['startup_ctx'] / a['peak_ctx']:.0%} of peak — "
                         "fixed overhead (system prompt, CLAUDE.md, tools, preloaded skills) dominates")
        tc = sum(a["tools"].values())
        if tc >= 10 and a["tool_errors"] / tc > FLAGS["tool_error_rate"]:
            flags.append(f"{a['label']}: {a['tool_errors']}/{tc} tool calls failed")
        for cmd, c in a["commands"].items():
            if c >= FLAGS["repeat_command"] and not re.search(r"regress|run\.sh|sim|verilator|slang|yosys|style", cmd):
                flags.append(f"{a['label']}: same command run {c}× — `{cmd[:80]}`")
        for n, name, cmd in a["big_results"]:
            if n >= FLAGS["big_tool_result_chars"]:
                flags.append(f"{a['label']}: {name} returned {k(n / 4)} tok — `{cmd[:80]}`")
    for a in agents:
        if a["packet_reads"] and a["doc_reads"]:
            flags.append(f"{a['label']}: read {len(a['doc_reads'])} doc file(s) outside its packet "
                         f"({', '.join(sorted(os.path.basename(x) for x in a['doc_reads'])[:4])}) — "
                         "add what was missing to map.yaml")
    if cap and len(agents) > cap and parallelism / cap < FLAGS["idle_parallelism"]:
        flags.append(f"run: achieved parallelism {parallelism:.2f} of cap {cap} — stages are serialized; pipeline more")
    L.append("## Efficiency flags")
    L.extend(f"- {f}" for f in flags) if flags else L.append("- none")
    L.append("")
    data = {"agents": [{kk: (v if not isinstance(v, (collections.Counter, dt.datetime)) else str(v))
                        for kk, v in a.items() if kk not in ("commands", "big_results", "packet_reads", "doc_reads")} for a in agents],
            "span_s": span, "agent_time_s": busy, "parallelism": parallelism, "flags": flags}
    return "\n".join(L), data


def main():
    a = sys.argv[1:]
    if not a:
        sys.exit(__doc__)
    run_dir = a.pop(0)
    md = js = None
    top, watch, cap = 10, 0, 0
    while a:
        o = a.pop(0)
        if o == "--md": md = a.pop(0)
        elif o == "--json": js = a.pop(0)
        elif o == "--top": top = int(a.pop(0))
        elif o == "--watch": watch = int(a.pop(0))
        elif o == "--cap": cap = int(a.pop(0))
        else: sys.exit(__doc__)
    if not cap:
        cap = max(1, min(16, (os.cpu_count() or 4) - 2))
    while True:
        text, data = report(run_dir, top, cap)
        if md:
            open(md, "w").write(text + "\n")
        if js:
            json.dump(data, open(js, "w"), indent=1, default=str)
        print(text)
        running = [x for x in data.get("agents", []) if x.get("status") == "running"]
        if not watch or (data and not running):
            break
        time.sleep(watch)
        print("\n" + "=" * 80 + "\n")


if __name__ == "__main__":
    main()
