# 09: Running coding agents in the project container

Sources: [sandboxing agents](https://docs.nvidia.com/ai-workbench/concepts/sandboxing-concept),
[install Claude Code in a project container](https://docs.nvidia.com/ai-workbench/quickstart/quickstart-claude-install),
[Claude Code sandboxing in a project container](https://docs.nvidia.com/ai-workbench/quickstart/quickstart-claude-sandbox),
[IDEs, agents and tools](https://docs.nvidia.com/ai-workbench/how-to/ides/ide-overview),
[Cursor](https://docs.nvidia.com/ai-workbench/how-to/ides/cursor).

## NVIDIA's model: defense in depth

1. **The container boundary is the floor.** In the container the agent runs as `workbench`
   without `sudo` (`sudo` exists only during build and `onStart.bash`). It can reach only the mounted
   repo on the host. The agent cannot override this.
2. **Process sandboxing** narrows what the agent's processes can touch: Claude Code uses
   bubblewrap, and Cursor uses Landlock, seccomp, and AppArmor. **In containers these run in a
   reduced or uncertain mode, and Cursor's may silently fall back to unsandboxed.**
3. **Behavioral controls** (permissions and hooks) gate tool calls. **Hooks are the most reliable
   agent-side control in containers.** Permission deny rules on Read and Edit don't stop
   `cat` in Bash. Use sandbox `denyRead` for OS-level enforcement.
4. **Guidance** (AGENTS.md, CLAUDE.md, skills) informs but **enforces nothing**. Anything
   that must hold needs a hook or the sandbox.
5. **Git review**: commit a baseline, let the agent work, then review diffs. Environment changes
   show up in the same diff because they are versioned files.

**Process sandboxes in containers do not isolate environment variables.** An agent with a shell can
read secrets from the environment. NVIDIA's answer is a `PreToolUse` hook that blocks Bash commands
mentioning secret names or dumping the environment. This template ships one:
[`.claude/hooks/nvwb-block-secrets.sh`](../../.claude/hooks/nvwb-block-secrets.sh).

## How this template implements it

| Layer | File | Active where |
|---|---|---|
| Project permissions and hooks | `.claude/settings.json` (committed) | host and container |
| Secret-exfiltration hook | `.claude/hooks/nvwb-block-secrets.sh` | host and container |
| Session context hook | `.claude/hooks/nvwb-session-context.sh` | host and container |
| Change-impact reminder | `.claude/hooks/nvwb-change-impact.sh` | host and container |
| Container sandbox settings (user scope) | `.claude/container/settings.json`, installed by `onStart.bash` when `NVWB_INSTALL_CLAUDE_SETTINGS=true` is in `variables.env` | container only |
| Claude Code install | opt-in block in `postBuild.bash` (`jq bubblewrap socat` + installer) | image |

### Enabling Claude Code inside the container

1. Uncomment the Claude Code block in `postBuild.bash`, then **rebuild**.
2. Add `NVWB_INSTALL_CLAUDE_SETTINGS=true` to `variables.env`, then **restart**.
3. Open a terminal in the container (JupyterLab, VS Code, or `nvwb-cli attach` from a human
   shell), `cd /project`, and run `claude`. The SessionStart hook should report container mode.
4. Optional: to keep Claude's history across restarts, add a **volume mount** with target
   `/home/workbench/.claude/` (adjust for your image user). Volume contents take precedence over
   build output. To reset, remove the volume.

NVIDIA's own guide instead clones a separate "sandbox configuration repository" into `~/.claude`
during `postBuild.bash`, which suits sharing one config across many projects. This template keeps
the config in the project and installs it at start instead. That approach is simpler for a single
project, and the config is reviewed in the same diff as the code. Both are valid.

### The container settings, explained

`.claude/container/settings.json` follows NVIDIA's example:

- `sandbox.enabled: true`, `enableWeakerNestedSandbox: true` (the container-compatible mode, which
  only loses a fresh `/proc` mount), `allowUnsandboxedCommands: false` (no retrying outside the
  sandbox), `autoAllowBashIfSandboxed: false` (Bash still asks).
- `denyWrite` protects the agent's own settings, hooks, and credentials, plus `/project/.claude/`.
  `denyRead` protects credentials.
- Permissions **deny** `sudo`, pip installs, `docker`, and `podman`, and **ask** before
  `git add` and `git commit`.
- The template adds one control of its own: edits to `onStart.bash`, `preBuild.bash`, and
  `postBuild.bash` **ask first**, and the sandbox blocks Bash writes to `onStart.bash`. These
  scripts run with `sudo` at the next build or start, so an agent edit to them is effectively a
  privileged action. A human should review it, even though the container boundary still holds.

## Other agents

- **Cursor:** a VS Code fork. Attach it to the running container. Its sandbox needs host
  prerequisites that containers may lack, and NVIDIA warns it can fall back silently. Its hooks
  reliably enforce only some exit codes. Rely on the container boundary and Git review.
- **Codex and others:** they read `AGENTS.md`. Without hooks, the container boundary and Git review
  are your enforcement.
