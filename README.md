# nvwb-bmad-template

A project-bootstrap template for **NVIDIA AI Workbench** that is ready for coding agents (Claude
Code, Codex, Cursor, anything that reads `AGENTS.md`) and works with **BMAD Method v7** agents.

It gives you three things:

1. **A valid AI Workbench project**: `.project/spec.yaml`, the standard `code/`, `data/`, and
   `models/` layout with Git LFS, and commented `preBuild.bash`, `postBuild.bash`, and `onStart.bash`.
2. **Agent instructions grounded in NVIDIA's docs**: `AGENTS.md` (rules and routing),
   `BOOTSTRAP.md` (setup runbook), and `docs/nvwb/` (sourced reference, verified 2026-12-09
   against AI Workbench release 2026.06.5, with documentation discrepancies called out).
3. **Enforcement and tooling, beyond advice**: lint, status, and bootstrap scripts built on NVIDIA's
   documented agent CLI convention; Claude Code hooks that block secret exfiltration and flag
   rebuild or restart requirements; a container sandbox profile; the official docs MCP server; and
   BMAD `rules.toml` that injects the AI Workbench facts into every BMAD agent.

## Quick start

Point your agent at `BOOTSTRAP.md` ("Follow BOOTSTRAP.md to set this project up"), or do it yourself:

```bash
# Path A: on a machine with AI Workbench (full local install or remote)
scripts/nvwb/bootstrap.sh create my-project --base "Python Basic" --path "$HOME/nvidia-workbench/my-project"

# Path B: template repo first, then clone it into AI Workbench
scripts/nvwb/init-spec.sh --name my-project --description "..."   # then commit and push
scripts/nvwb/bootstrap.sh clone <your-repo-url> --path "$HOME/nvidia-workbench/my-project"

# Path C: add only the agent/BMAD layer to an existing AI Workbench project
scripts/nvwb/overlay.sh /abs/path/to/project
```

> AI Workbench must create or clone the project itself. A plain `git clone` or `git init` is
> never registered. In Path B, the normal clone is only for editing the template before you push it.

## Layout

```
AGENTS.md                 rules every agent follows: modes, hard rules, change-impact table, routing
CLAUDE.md                 @AGENTS.md + Claude Code specifics
BOOTSTRAP.md              phase-by-phase setup runbook (install -> integrations -> project -> build -> BMAD)
.project/spec.yaml        AI Workbench project spec (no comments: AI Workbench rewrites it)
requirements.txt apt.txt  packages (rebuild)
preBuild.bash postBuild.bash  build-time scripts (rebuild; cannot see /project)
onStart.bash              runs at every container start (restart; 2026.06.5+)
variables.env             non-secret runtime variables (restart)
code/ data/ models/       Git / Git LFS / Git LFS; data/scratch/ is ignored
docs/nvwb/                sourced AI Workbench reference for agents (+ bmad/ and examples/)
scripts/nvwb/             lib.sh, status.sh, lint.sh, bootstrap.sh, init-spec.sh, overlay.sh
.claude/                  settings, hooks, skills (nvwb-host, nvwb-container), container sandbox profile
.mcp.json                 official AI Workbench docs MCP server
_bmad/custom/rules.toml   BMAD v7 cross-skill rules (AI Workbench facts + role checklists)
```

## Requirements

- Host scripts: bash, `jq`, `python3` (for `init-spec.sh`), and AI Workbench's `nvwb-cli` for anything
  beyond linting.
- BMAD (optional): Node.js 22+, npm, git, `uv`. See `docs/nvwb/bmad/README.md`.

## Keeping it current

AI Workbench ships often. To refresh `docs/nvwb/`, ask your agent to re-read the source pages
(every page is listed at https://docs.nvidia.com/ai-workbench/llms.txt and available as `.md`),
diff them against the reference, and update the "verified" date in `docs/nvwb/README.md`. Treat
`nvwb-cli <command> --help` as the source of truth for CLI flags.

## Provenance

The facts come from NVIDIA's AI Workbench documentation, which each page cites. Community and field
guidance is collected in `docs/nvwb/11-community-notes.md` and labeled `[community]` in lint
output. BMAD integration follows the BMAD-METHOD v7 docs. This template is not affiliated with or
endorsed by NVIDIA or the BMAD project.
