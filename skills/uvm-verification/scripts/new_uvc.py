#!/usr/bin/env python3
"""Generate a one-role UVM UVC (master or slave) from references/templates-advanced.md.

usage: new_uvc.py --name <name> --role master|slave --out <dir>

Writes the blocks marked `<!-- uvc:common <file> -->` plus the blocks of the
chosen role (`<!-- uvc:master ... -->` or `<!-- uvc:slave ... -->`), with the
placeholder `xx` / `XX` replaced by the name, and fills the package's
`// uvc:role-includes` line with that role's files. Existing files are never
overwritten. Prints the files written.
"""
import argparse
import os
import re
import sys

TEMPLATE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "references", "templates-advanced.md")
BLOCK_RE = re.compile(r"^<!-- uvc:(common|master|slave) (\S+) -->\n```[\w-]*\n(.*?)^```$", re.M | re.S)
ROLE_MARK = "// uvc:role-includes"


def placeholder(text, name):
    """Replace xx / XX not embedded in a longer alphanumeric word (`_` separates)."""
    text = re.sub(r"(?<![A-Za-z0-9])xx(?![A-Za-z0-9])", name.lower(), text)
    return re.sub(r"(?<![A-Za-z0-9])XX(?![A-Za-z0-9])", name.upper(), text)


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--name", required=True, help="UVC name, e.g. axi_lite (replaces xx)")
    ap.add_argument("--role", required=True, choices=("master", "slave"))
    ap.add_argument("--out", required=True, help="output directory (created if missing)")
    ap.add_argument("--template", default=TEMPLATE, help=argparse.SUPPRESS)
    a = ap.parse_args()

    if not re.fullmatch(r"[a-z][a-z0-9_]*", a.name):
        sys.exit("new_uvc: --name must be lower-case [a-z][a-z0-9_]*")
    with open(a.template, encoding="utf-8") as f:
        md = f.read()
    blocks = [(role, fname, body) for role, fname, body in BLOCK_RE.findall(md) if role in ("common", a.role)]
    if not any(role == a.role for role, _, _ in blocks):
        sys.exit(f"new_uvc: no uvc:{a.role} blocks in {a.template}")

    # Role files go into the package in template order (all are `include files).
    role_incs = [placeholder(f, a.name) for r, f, _ in blocks if r == a.role and f.endswith(".sv")]
    outputs = []
    for role, fname, body in blocks:
        text = placeholder(body, a.name)
        if fname.endswith("_pkg.sv"):
            lines = []
            for line in text.splitlines(keepends=True):
                lines.append(line)
                if line.strip() == ROLE_MARK:
                    indent = line[: len(line) - len(line.lstrip())]
                    lines += [f'{indent}`include "{inc}"\n' for inc in role_incs]
            if not any(l.strip() == ROLE_MARK for l in lines):
                sys.exit(f"new_uvc: {fname} has no '{ROLE_MARK}' line")
            text = "".join(lines)
        outputs.append((os.path.join(a.out, placeholder(fname, a.name)), text))

    clash = [p for p, _ in outputs if os.path.exists(p)]
    if clash:
        sys.exit("new_uvc: refusing to overwrite existing files:\n  " + "\n  ".join(clash))
    os.makedirs(a.out, exist_ok=True)
    for path, text in outputs:
        with open(path, "x", encoding="utf-8") as f:
            f.write(text)
        print(path)


if __name__ == "__main__":
    main()
