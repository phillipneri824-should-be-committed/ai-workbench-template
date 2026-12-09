# AI Workbench reference for agents

These pages condense NVIDIA's official AI Workbench documentation into the rules an agent needs.
Each page lists its sources. Where NVIDIA's docs contradict themselves, the page says so under
**Doc discrepancies**.

- **Verified against:** https://docs.nvidia.com/ai-workbench/ on 2026-12-09 (latest release
  noted there: **2026.06.5**, which added `onStart.bash` and Ubuntu 26.04 support).
- **Authority order:** official docs > these pages > community notes ([`11-community-notes.md`](11-community-notes.md)).
- **Live sources for agents:** any page as Markdown: `https://docs.nvidia.com/ai-workbench/<path>.md`.
  The full index is at `https://docs.nvidia.com/ai-workbench/llms.txt`, and the MCP server is at
  `https://docs.nvidia.com/ai-workbench/_mcp/server`.
- **CLI ground truth:** `nvwb-cli <command> --help`. NVIDIA calls the built-in help "the
  authoritative reference for command syntax".

| Page | Covers |
|---|---|
| [agent-brief.md](agent-brief.md) | One-page facts sheet that BMAD loads into every session |
| [01-concepts.md](01-concepts.md) | Projects, locations, containers, build vs runtime, where state lives |
| [02-spec-yaml.md](02-spec-yaml.md) | `.project/spec.yaml` field reference and editing rules |
| [03-environment.md](03-environment.md) | Base images, packages, `preBuild`/`postBuild`/`onStart`, custom containers |
| [04-runtime.md](04-runtime.md) | Env vars, secrets, mounts, GPUs, shared memory |
| [05-apps-and-proxy.md](05-apps-and-proxy.md) | Web apps, processes, the proxy and `PROXY_PREFIX`, IDEs |
| [06-compose.md](06-compose.md) | Multi-container (Docker Compose) environments |
| [07-cli-for-agents.md](07-cli-for-agents.md) | Calling `nvwb-cli` from scripts and agents: flags, JSON, state machine |
| [08-git.md](08-git.md) | Managed vs native Git, LFS, publishing, cloning |
| [09-agent-sandboxing.md](09-agent-sandboxing.md) | Running coding agents in the project container safely |
| [10-troubleshooting.md](10-troubleshooting.md) | Logs, runtime files, build assistant, common failures |
| [11-community-notes.md](11-community-notes.md) | Field notes not in the official docs (clearly labeled) |
| [bmad/](bmad/README.md) | How BMAD Method agents fit into an AI Workbench project |
| [examples/](examples/) | Copy-paste snippets: custom app, compose stack, volume cache |
