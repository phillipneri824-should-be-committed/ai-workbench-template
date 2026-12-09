# AI Workbench definition of done (for Amelia, `bmad-agent-dev`, and `bmad-build`)

Before marking a story **built**:

1. **Mode checked.** You know whether you are on the host, in the container, or detached
   (`scripts/nvwb/status.sh`), and you used only that mode's tools.
2. **No ad hoc installs.** Every new dependency is in `requirements.txt` (pinned), `apt.txt`, or a
   build script. Nothing was `pip install`ed or `apt install`ed directly into a running container.
3. **Build-context safe.** Build scripts don't reference `/project/` or `variables.env` values.
   Anything that needs the repo at runtime is in `onStart.bash` and is idempotent and non-blocking.
4. **Secrets safe.** New secrets are declared by name in `execution.secrets`, and no values appear
   in code, logs, commits, or `variables.env`. You never printed a secret.
5. **Lint passes:** `scripts/nvwb/lint.sh` exits 0, or every warning is explained.
6. **Follow-up stated.** The build summary names the required action (rebuild, restart, compose
   restart, or none) and any `hitl` step.
7. **Verified on AI Workbench (host mode):** rebuilt or restarted as needed, `status -o json` shows
   `BUILD_COMPLETE` (and `RUNNING` for apps the story touches), and web apps work through the proxy.
   In container mode, say that verification is pending the user's rebuild or restart.
8. **Git clean.** No unrelated changes in the working tree (AI Workbench commits all selected
   changes). Terminal Git workflows are finished in the terminal.
