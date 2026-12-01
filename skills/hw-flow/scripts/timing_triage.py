#!/usr/bin/env python3
"""Open-source timing triage for RTL: rank and classify critical paths, cluster
them by register pair, and point at the RTL line — compact output for agents.

tier0  Yosys only, no library: logic levels into every flop/output endpoint
       (seconds). Use inside the RTL-generation loop.
tier1  Yosys + ABC mapped onto a real .lib, then OpenSTA (`sta` or `openroad`)
       with an SDC (minutes). Ideal clocks, no wires: ranks paths and compares
       before/after a fix; it is not signoff. --report parses an existing
       OpenSTA `report_checks` text report instead of running the tools.

Classes: DEPTH (levels over budget) · FANOUT (high-fanout net on the path; a
warning — ABC buffers less than commercial synthesis) · CDC (launch and capture
clocks differ: a constraint question, not an RTL fix) · IO (port start/end:
check the interface budget) · MIXED. CLOCK and WIRE do not exist without CTS
and placement.

usage:
  timing_triage.py tier0 --top T (--budget LVLS | --period PS --gate-ps PS) [opts] FILES|-f F
  timing_triage.py tier1 --top T --lib L.lib (--sdc S | --period PS --clock CLK) [opts] FILES|-f F
  timing_triage.py tier1 --report sta.rpt --period PS [opts]
opts: --fanout N (32) --margin F (0.20) --top-n N (10) --json OUT --read 'yosys read cmd'
exit: 0 nothing over budget, 1 paths over budget, 2 tool/input error
"""
import argparse, collections, json, math, os, re, shutil, subprocess, sys, tempfile

GATES = {"$_AND_", "$_NAND_", "$_OR_", "$_NOR_", "$_XOR_", "$_XNOR_", "$_MUX_",
         "$_ANDNOT_", "$_ORNOT_", "$_NMUX_", "$_AOI3_", "$_OAI3_", "$_AOI4_", "$_OAI4_"}
FREE = {"$_NOT_", "$_BUF_"}                     # 0 levels: absorbed by mapping
SEQ = re.compile(r"^\$_(S?DFF|DFFE|SDFFE|SDFFCE|ALDFF|DFFSR|DFFSRE|DLATCH|SR)")


def die(msg):
    print(f"timing_triage: {msg}", file=sys.stderr); sys.exit(2)


def read_filelist(path):
    files, incs, defs = [], [], []
    base = os.path.dirname(os.path.abspath(path))
    for tok in open(path).read().split():
        if tok.startswith("//") or tok.startswith("#"): continue
        if tok.startswith("+incdir+"): incs += [os.path.join(base, d) for d in tok[8:].split("+") if d]
        elif tok.startswith("+define+"): defs += [d for d in tok[8:].split("+") if d]
        elif tok.startswith("-"): continue
        else: files.append(os.path.join(base, os.path.expandvars(tok)))
    return files, incs, defs


def read_cmds(a):
    files, incs, defs = list(a.files), [], []
    if a.f:
        f, i, d = read_filelist(a.f); files += f; incs += i; defs += d
    if not files: die("no RTL files (give FILES or -f filelist)")
    if a.read: return [a.read.replace("{files}", " ".join(files))]
    opts = " ".join([f"-I{i}" for i in incs] + [f"-D{d}" for d in defs])
    return [f"read_verilog -sv {opts} {' '.join(files)}"]


def yosys(script, workdir):
    if not shutil.which("yosys"): die("yosys not on PATH")
    sf = os.path.join(workdir, "run.ys")
    open(sf, "w").write("\n".join(script) + "\n")
    r = subprocess.run(["yosys", "-q", "-l", os.path.join(workdir, "yosys.log"), "-s", sf],
                       capture_output=True, text=True)
    if r.returncode:
        err = [l for l in (r.stdout + r.stderr).splitlines() if "ERROR" in l or "rror:" in l]
        die("yosys failed: " + (err[0] if err else (r.stderr or r.stdout).strip()[-300:]))


def base_name(n):
    n = n.replace("\\", "").strip()
    n = re.sub(r"\$_\w+$", "", n)                # yosys cell-type suffix: q_reg[3]$_DFF_P_
    n = re.sub(r"(\[\d+\])+$", "", n)
    n = re.sub(r"_reg$", "", n)
    return n


# ---------------------------------------------------------------- tier 0
def tier0(a):
    if a.budget is None:
        if not (a.period and a.gate_ps): die("tier0 needs --budget or --period with --gate-ps")
        a.budget = int(a.period * (1 - a.margin) // a.gate_ps)
    with tempfile.TemporaryDirectory() as wd:
        js = os.path.join(wd, "g.json")
        yosys(read_cmds(a) + [f"hierarchy -top {a.top}", f"synth -flatten -top {a.top}",
                              "abc -g AND,NAND,OR,NOR,XOR,XNOR,MUX", "opt_clean", f"write_json {js}"], wd)
        mod = json.load(open(js))["modules"][a.top]

    names = {}                                  # bit -> readable name, prefer public + short
    for n, v in sorted(mod["netnames"].items(), key=lambda kv: (kv[1].get("hide_name", 0), len(kv[0]))):
        for i, b in enumerate(v["bits"]):
            if isinstance(b, int) and b not in names:
                names[b] = n if len(v["bits"]) == 1 else f"{n}[{i}]"
    nm = lambda b: names.get(b, f"n{b}")

    driver, fan, comb, ends, unknown = {}, collections.Counter(), [], [], 0
    for cname, c in mod["cells"].items():
        t, conn, dirs = c["type"], c["connections"], c.get("port_directions", {})
        src = c.get("attributes", {}).get("src", "")
        seq = bool(SEQ.match(t))
        for p, bits in conn.items():                # data fanout only: skip clock/async pins
            if dirs.get(p) == "input" and not (seq and (p == "C" or (p in "RS" and not t.startswith("$_SDFF")))):
                for b in bits:
                    if isinstance(b, int): fan[b] += 1
        if t in GATES or t in FREE:
            ins = [b for p, bits in conn.items() if dirs.get(p) == "input" for b in bits]
            out = conn["Y"][0]
            driver[out] = len(comb); comb.append((t, ins, out, src))
        elif seq:
            pins = ["D", "E"] + (["R"] if t.startswith("$_SDFF") else [])
            q = conn.get("Q", [None])[0]
            for p in pins:
                for b in conn.get(p, []):
                    ends.append((b, nm(q) if q is not None else cname, p, src))
        else:
            unknown += 1                        # black box: outputs start, inputs end
            for p, bits in conn.items():
                if dirs.get(p) == "input":
                    for b in bits: ends.append((b, cname, p, src))
    for pn, p in mod["ports"].items():
        if p["direction"] == "output":
            for i, b in enumerate(p["bits"]):
                fan[b] += 1; ends.append((b, pn if len(p["bits"]) == 1 else f"{pn}[{i}]", "port", ""))

    in_ports = {b for p in mod["ports"].values() if p["direction"] == "input" for b in p["bits"]}

    # topological arrival (levels) with predecessor for path recovery
    arr, pred = {}, {}
    indeg = [sum(1 for b in ins if b in driver) for _, ins, _, _ in comb]
    users = collections.defaultdict(list)
    for k, (_, ins, _, _) in enumerate(comb):
        for b in ins:
            if b in driver: users[b].append(k)
    ready = [k for k, d in enumerate(indeg) if d == 0]
    done = 0
    while ready:
        k = ready.pop(); done += 1
        t, ins, out, _ = comb[k]
        best = max((b for b in ins if isinstance(b, int)), key=lambda b: arr.get(b, 0), default=None)
        arr[out] = (arr.get(best, 0) if best is not None else 0) + (0 if t in FREE else 1)
        pred[out] = best
        for u in users[out]:
            indeg[u] -= 1
            if indeg[u] == 0: ready.append(u)
    loops = len(comb) - done

    def trace(b):
        path, hist, worst_fo = [], collections.Counter(), (0, "")
        while isinstance(b, int) and b in driver:
            t = comb[driver[b]][0]
            if t not in FREE: hist[t.strip("$_")] += 1
            if fan[b] > worst_fo[0]: worst_fo = (fan[b], nm(b))
            path.append(b); b = pred.get(b)
        return (nm(b) if isinstance(b, int) else str(b)), hist, worst_fo, b in in_ports

    rows = []
    for b, end, pin, src in ends:
        if not isinstance(b, int): continue
        lv = arr.get(b, 0)
        if lv <= a.budget: continue
        start, hist, (fo, fonet), from_port = trace(b)
        cls = "IO" if from_port or pin == "port" else "FANOUT" if fo > a.fanout else "DEPTH"
        rows.append(dict(start=start, end=end, pin=pin, levels=lv, over=lv - a.budget, cls=cls,
                         gates=dict(hist), fanout=fo, fanout_net=fonet, src=src))
    hot = sorted(((fan[b], nm(b)) for b in fan if fan[b] > a.fanout and isinstance(b, int)), reverse=True)
    header = (f"tier0 {a.top}: {len(ends)} endpoints, budget {a.budget} lvls, "
              f"{len(rows)} over" + (f" (worst {max(r['levels'] for r in rows)})" if rows else "")
              + (f", {unknown} black-box cells" if unknown else "")
              + (f", {loops} cells in combinational loops (ignored)" if loops else ""))
    report(a, header, rows, key="over",
           extra=[f"FANOUT nets > {a.fanout}: " + ", ".join(f"{n}({f})" for f, n in hot[:8])] if hot else [])
    return 1 if rows else 0


# ---------------------------------------------------------------- tier 1
PIN = re.compile(r"(-?[\d.]+)\s+(-?[\d.]+)\s+[\^v]\s+(\S+)\s+\(([^)]+)\)\s*$")
NET = re.compile(r"^\s*(\d+)\s+[\d.]+\s+(?:[\d.]+\s+)?(\S+)\s+\(net\)")
CLK = re.compile(r"clocked by (\S+?)\)?$")


def parse_sta(text):
    paths = []
    for blk in text.split("Startpoint: ")[1:]:
        lines = blk.splitlines()
        sp_line = lines[0]
        ep_line = next((l for l in lines if l.startswith("Endpoint: ")), "Endpoint: ?")[10:]
        slack = next((float(m[1]) for l in lines if (m := re.search(r"(-?[\d.]+)\s+slack", l))), None)
        if slack is None: continue
        stages, fanout_of, in_data = [], {}, False
        for l in lines:
            if "data arrival time" in l: break
            if (m := NET.match(l)): fanout_of[m[2]] = int(m[1]); stages and stages[-1].update(fo=int(m[1])); continue
            if (m := PIN.search(l)):
                pin, cell = m[3], m[4]
                stages.append(dict(pin=pin, cell=cell, delay=float(m[1]), fo=0))
        sp, ep = sp_line.split(" (")[0], ep_line.split(" (")[0]
        sclk, eclk = CLK.search(sp_line.rstrip(")")), CLK.search(ep_line.rstrip(")"))
        paths.append(dict(start=sp, end=ep, slack=slack, stages=stages,
                          sclk=sclk[1] if sclk else None, eclk=eclk[1] if eclk else None,
                          sport="port" in sp_line.split(" (", 1)[-1], eport="port" in ep_line.split(" (", 1)[-1]))
    return paths


def lib_time_unit_ns(lib):
    with open(lib, errors="replace") as fh:
        for line in fh:
            if (m := re.search(r'time_unit\s*:\s*"?(\d+)\s*(ps|ns)', line)):
                return int(m[1]) * (1 if m[2] == "ns" else 1e-3)
    return 1.0


def run_sta(a, wd):
    netlist = os.path.join(wd, "net.v")
    yosys(read_cmds(a) + [f"hierarchy -top {a.top}", f"synth -flatten -top {a.top}",
                          f"dfflibmap -liberty {a.lib}", f"abc -liberty {a.lib} -D {a.period}",
                          "setundef -zero", "opt_clean -purge", "splitnets -ports",
                          f"write_verilog -noattr -noexpr {netlist}"], wd)
    left = sorted(set(re.findall(r"\\\$_\w+", open(netlist).read())))
    if left: die(f"generic cells left after mapping (library lacks them?): {', '.join(left[:5])}")
    unit = lib_time_unit_ns(a.lib)
    sdc = a.sdc
    if not sdc:
        if not a.clock: die("tier1 needs --sdc or --clock (with --period)")
        sdc = os.path.join(wd, "auto.sdc")
        per = a.period / 1000.0 / unit
        open(sdc, "w").write(
            f"create_clock -name {a.clock} -period {per:g} [get_ports {a.clock}]\n"
            f"set_input_delay 0 -clock {a.clock} [delete_from_list [all_inputs] [get_ports {a.clock}]]\n"
            f"set_output_delay 0 -clock {a.clock} [all_outputs]\n")
    tool = a.sta or shutil.which("sta") or shutil.which("openroad")
    if not tool: die("OpenSTA not found: put `sta` or `openroad` on PATH or pass --sta")
    rpt = os.path.join(wd, "sta.rpt")
    for flag in ("-group_path_count", "-group_count"):        # renamed in newer OpenSTA
        tcl = os.path.join(wd, "sta.tcl")
        open(tcl, "w").write(
            f"read_liberty {a.lib}\nread_verilog {netlist}\nlink_design {a.top}\nread_sdc {sdc}\n"
            f"report_checks -path_delay max {flag} 2000 -endpoint_path_count 1 "
            f"-fields {{fanout cap slew}} -digits 4 > {rpt}\nexit\n")
        cmd = [tool, "-exit", tcl] if os.path.basename(tool) == "openroad" else [tool, "-no_splash", "-exit", tcl]
        r = subprocess.run(cmd, capture_output=True, text=True)
        out = r.stdout + r.stderr
        if "unknown" in out.lower() and flag in out: continue
        if r.returncode or not os.path.exists(rpt):
            die("OpenSTA failed: " + out.strip()[-300:])
        return open(rpt).read(), unit
    die("OpenSTA rejected both report_checks count flags")


def tier1(a):
    if not a.period: die("tier1 needs --period PS")
    if a.report:
        text, unit = open(a.report).read(), (lib_time_unit_ns(a.lib) if a.lib else 1.0)
    else:
        if not (a.top and a.lib): die("tier1 needs --top and --lib (or --report)")
        with tempfile.TemporaryDirectory() as wd:
            text, unit = run_sta(a, wd)
    period = a.period / 1000.0 / unit                          # in library units
    need = a.margin * period                                   # required slack margin
    paths = parse_sta(text)
    if not paths: die("no paths parsed from the STA report")
    delays = sorted(s["delay"] for p in paths for s in p["stages"] if s["delay"] > 0)
    med = delays[len(delays) // 2] if delays else 1.0
    rows = []
    for p in paths:
        if p["slack"] >= need: continue
        st = p["stages"]
        inst = lambda s: s["pin"].rsplit("/", 1)[0] if "/" in s["pin"] else None
        ends_i = {inst(st[0]), inst(st[-1])} if st else set()  # launch and capture flops
        levels = len({inst(s) for s in st} - ends_i - {None})
        budget = int((period - need) // med) if med else 0
        fo = max(st, key=lambda s: s["fo"], default={"fo": 0, "pin": ""})
        ds = [s["delay"] for s in st if s["delay"] > 0]
        worst_stage = (max(ds) / med) if ds else 0
        if p["sclk"] and p["eclk"] and p["sclk"] != p["eclk"]: cls = "CDC"
        elif p["sport"] or p["eport"]: cls = "IO"
        elif fo["fo"] > a.fanout or worst_stage > 3: cls = "FANOUT"
        elif levels > budget: cls = "DEPTH"
        else: cls = "MIXED"
        rows.append(dict(start=p["start"], end=p["end"], slack=round(p["slack"], 4),
                         over=round(need - p["slack"], 4), levels=levels, cls=cls,
                         fanout=fo["fo"], fanout_net=fo["pin"],
                         clocks=f"{p['sclk']}->{p['eclk']}" if cls == "CDC" else ""))
    wns = min(p["slack"] for p in paths)
    tns = sum(min(p["slack"], 0) for p in paths)
    header = (f"tier1 {a.top or a.report}: {len(paths)} paths, period {period:g}, "
              f"margin {need:.3g}, WNS {wns:.4g}, TNS {tns:.4g}, {len(rows)} under margin "
              f"(median stage {med:.3g})")
    report(a, header, rows, key="over")
    return 1 if rows else 0


# ---------------------------------------------------------------- output
def report(a, header, rows, key, extra=()):
    clusters = collections.OrderedDict()
    for r in rows:
        k = (base_name(r["start"]), base_name(r["end"]), r["cls"])
        c = clusters.setdefault(k, dict(start=k[0], end=k[1], cls=k[2], score=0, n=0, worst=None))
        c["score"] = round(c["score"] + r[key], 4); c["n"] += 1
        if c["worst"] is None or r[key] > c["worst"][key]: c["worst"] = r
    ranked = sorted(clusters.values(), key=lambda c: -c["score"])
    print(header)
    for i, c in enumerate(ranked[:a.top_n], 1):
        w = c["worst"]
        detail = f"lvls {w['levels']}"
        if "slack" in w: detail += f" slack {w['slack']}"
        if w.get("gates"): detail += " [" + " ".join(f"{g}x{n}" for g, n in sorted(w["gates"].items(), key=lambda x: -x[1])) + "]"
        if w["cls"] == "FANOUT": detail += f" fo {w['fanout']}@{w['fanout_net']}"
        if w.get("clocks"): detail += f" {w['clocks']}"
        if w.get("src"): detail += f" src {w['src']}"
        print(f"{i:>2} {c['cls']:<6} score {c['score']:<7} n={c['n']:<4} {c['start']} -> {c['end']}  {detail}")
    if len(ranked) > a.top_n: print(f"   ... {len(ranked) - a.top_n} more clusters (--top-n / --json)")
    for e in extra: print(e)
    if a.json:
        json.dump(dict(header=header, clusters=ranked, paths=rows), open(a.json, "w"), indent=1)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("tier", choices=["tier0", "tier1"])
    ap.add_argument("files", nargs="*")
    ap.add_argument("-f", help="filelist (+incdir+, +define+ honoured)")
    ap.add_argument("--top")
    ap.add_argument("--read", help="custom yosys read command; {files} is replaced by the file list")
    ap.add_argument("--budget", type=int, help="tier0: logic-level budget")
    ap.add_argument("--period", type=float, help="clock period in ps")
    ap.add_argument("--gate-ps", type=float, help="tier0: typical gate delay in ps for the target library")
    ap.add_argument("--margin", type=float, default=0.20, help="fraction of the period held back (default 0.20)")
    ap.add_argument("--fanout", type=int, default=32)
    ap.add_argument("--lib"); ap.add_argument("--sdc"); ap.add_argument("--clock")
    ap.add_argument("--sta", help="path to sta or openroad binary")
    ap.add_argument("--report", help="tier1: parse this OpenSTA report_checks text instead of running tools")
    ap.add_argument("--top-n", type=int, default=10)
    ap.add_argument("--json")
    a = ap.parse_args()
    if a.tier == "tier0" and not a.top: die("--top is required")
    sys.exit(tier0(a) if a.tier == "tier0" else tier1(a))


if __name__ == "__main__":
    main()
