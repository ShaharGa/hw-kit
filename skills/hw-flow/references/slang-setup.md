# slang / slang-server setup

slang is a fully LRM-compliant SystemVerilog compiler front end. Use it as the
**first** check on every edit: it is fast (sub-second for a UVM testbench),
needs no license, elaborates UVM, and catches errors that Verilator and
Icarus accept or can't parse.

## Install

1. Python bindings (also give the scripts a fallback driver):
   ```bash
   pip install pyslang
   ```
2. `slang` CLI binary: prebuilt releases at
   https://github.com/MikePopoloski/slang/releases, or build:
   ```bash
   git clone https://github.com/MikePopoloski/slang.git && cd slang && cmake -B build && cmake --build build -j
   ```
3. `slang-server` (LSP): binaries at
   https://github.com/hudson-trading/slang-server/releases; also in
   mason.nvim (`:MasonInstall slang-server`) and the VS Code extension
   `Hudson-River-Trading.vscode-slang`. Put the binary on `PATH` for Claude Code.

## slang command line (verified flags)

| Flag | Meaning |
|---|---|
| `-f <file.f>` | Filelist (also holds `+incdir+`, `+define+`, `-y`, `-I`, `-D`) |
| `--top <name>` | Top module(s) |
| `-I <dir>` / `-D NAME[=v]` | Include dir / define |
| `-y <dir> --libext .sv` | Library directory search for unresolved modules |
| `--single-unit` | Treat all files as one compilation unit (legacy macro-heavy code) |
| `--lint-only` | Skip requiring a full elaborated design |
| `--ignore-unknown-modules` | Partial designs / black boxes |
| `--std 1800-2017` `--timescale 1ns/1ps` | Language version / default timescale |
| `-Wextra`, `-Weverything`, `-Wno-<name>` | Warning control |

Lint a block:
```bash
python3 ~/.claude/skills/hw-flow/scripts/slang_check.py -- -f blk.f --top blk -Wextra -Wwidth-trunc -Wwidth-expand
```

Elaborate a UVM testbench (exclude library noise from the report):
```bash
python3 ~/.claude/skills/hw-flow/scripts/slang_check.py --exclude $UVM_HOME/src -- -I $UVM_HOME/src -DUVM_NO_DPI $UVM_HOME/src/uvm_pkg.sv -f tb.f --top tb_top
```

## Project config for slang-server

`.slang/server.json` (commit it):
```json
{
  "flags": "-f blk.f --top tb_top",
  "index": [{ "dirs": ["rtl", "tb"], "excludeDirs": ["build", "sim_out"] }]
}
```
User defaults go in `~/.slang/server.json`; personal overrides in
`.slang/local/server.json` (git-ignore it). Lists append, scalars override.
`"build": "./blk.f"` opens a build file at start;
`"incdirs"` and `"env"` (for `$VAR` expansion) are also available.

## VS Code (highlighting, go-to-definition, live errors)

1. Install the extension: `code --install-extension Hudson-River-Trading.vscode-slang`.
2. Open the project root folder; accept the prompt to download `slang-server`
   (or set the VS Code setting `slang.path` to a self-built binary).
3. Commit `.slang/server.json` as above, `flags` pointing at the same `<blk>.f`
   the agents use. Command palette → **slang: Auto-configure** can generate a
   first version.
4. Commit `.vscode/settings.json` so every SV extension gets SV highlighting:
   ```json
   { "files.associations": { "*.sv": "systemverilog", "*.svh": "systemverilog", "*.vh": "systemverilog" } }
   ```
5. Check: keywords coloured, Ctrl+click jumps to the declaration, a typo shows a
   squiggle. Colours but no Ctrl+click → the `flags` path is wrong.

Only `slang.path` is a documented VS Code setting; everything else lives in
`server.json`.

## Claude Code integration

Claude Code takes LSP servers only from plugins. This repo ships one at
`plugins/slang-lsp/` (an `.lsp.json` that maps `.sv/.svh/.v/.vh` to
`slang-server`). Once it's installed, agents get the `LSP` tool (definition,
references, hover, symbols, call hierarchy), and diagnostics after every edit.

Install it (once per machine):
```bash
claude plugin marketplace add ~/hw-kit
```
```bash
claude plugin install slang-lsp@hw-kit --scope user
```

Limitations:
- Cloud sessions do not start plugin language servers. There, agents fall back
  to `slang_check.py` + `sv_outline.py`, which give the same diagnostics and
  structure.
- The plugin invokes `slang-server` with no arguments (stdio). If your build
  needs different arguments, edit `plugins/slang-lsp/.lsp.json`.

## Synthesis through slang (Yosys)

Yosys's built-in SystemVerilog frontend silently mis-builds packed arrays of
structs and rejects `$bits(pkg::type)`, type casts, and header imports. Use the
slang frontend instead — same language support as the rest of the flow:
```bash
pip install yowasp-yosys
```
```bash
yowasp-yosys -p "read_slang -j 1 -I common -f rtl/blk.f --top blk_top; synth -top blk_top; stat"
```
`-j 1` is required for the WebAssembly build (it cannot start threads), and it
only sees files under the directory it starts in: run it from the project root
and keep every path in the command and the filelist relative to that root
(absolute or `../` paths fail with "No such file or directory"). A native
Yosys with the yosys-slang plugin (`yosys -m slang`, e.g. from OSS CAD Suite) is
faster and needs no `-j 1`.
