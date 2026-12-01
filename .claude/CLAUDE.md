# hw-kit

Claude Code hardware design kit (RTL + UVM), linked into `~/.claude/`:
hw-kit/
├── skills/   -> ~/.claude/skills/   (hw-flow, rtl-design, uvm-verification, hw-spec-docs)
├── agents/   -> ~/.claude/agents/   (one .md per subagent)
└── plugins/  installed via `claude plugin marketplace add ~/hw-kit` (slang LSP)

A new skill is a directory under `skills/` with `SKILL.md` (YAML frontmatter `name` + `description`); a new agent is a file under `agents/`.
