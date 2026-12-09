# AI Workbench story checklist (for Sofia, `bmad-agent-po`)

When a story touches the environment, its acceptance criteria and notes include:

- **Environment delta:** the exact files and entries that change, such as `requirements.txt: +httpx==0.27.2`,
  `spec.yaml execution.apps: +api`, or `compose.yaml: +qdrant`.
- **Follow-up required:** one of *rebuild*, *restart*, *compose restart*, or *none*. Rebuild covers
  build files and `spec.yaml` environment or layout. Restart covers `variables.env`, `onStart.bash`,
  and `spec.yaml` execution.
- **Human-in-the-loop steps** (mark the story `hitl`): entering a secret value, creating a host mount
  source directory, connecting an integration, choosing a location, or anything needing `sudo`.
- **Verification on AI Workbench:** for example "after rebuild, `nvwb-cli status -o json` shows
  `BUILD_COMPLETE` and app `api` reaches `RUNNING`", or "the web app loads through the AI Workbench
  proxy URL".
- **Ordering:** a story that adds a dependency or service comes before the stories that use it
  (`after` link). Keep setup inside the story that needs it rather than splitting it out (BMAD
  sizing rule).
- **Data:** where new data or models live, and that they fit the Git LFS quota or use a mount.
