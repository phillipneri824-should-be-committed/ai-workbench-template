@AGENTS.md

## Claude Code specifics

- Project settings in `.claude/settings.json` deny `sudo`, ad hoc package installs, and Bash
  commands that read secret variables. They also add hooks:
  - `SessionStart` prints the execution mode and AI Workbench state.
  - `PreToolUse(Bash)` blocks commands that reference secrets declared in `spec.yaml`.
  - `PostToolUse(Edit|Write)` reminds you which rebuild or restart a file change requires.
- Two skills ship with the project: `nvwb-host` (driving `nvwb-cli` from the host) and
  `nvwb-container` (working inside the project container).
- `.mcp.json` connects the official AI Workbench docs MCP server. Use it when `docs/nvwb/` doesn't
  answer a question.
- Inside the project container, `onStart.bash` installs `.claude/container/settings.json` as your
  user settings if you opt in. It turns on the sandbox with `enableWeakerNestedSandbox`, which
  NVIDIA recommends for containers. See `docs/nvwb/09-agent-sandboxing.md`.
