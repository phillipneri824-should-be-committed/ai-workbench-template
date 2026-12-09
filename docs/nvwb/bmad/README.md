# BMAD Method in an AI Workbench project

This template is built to work with **BMad Method v7**, the current release as of 2026-12-09
(v6.12 is the frozen legacy line). Sources:
[README](https://github.com/bmad-code-org/BMAD-METHOD),
[install](https://github.com/bmad-code-org/BMAD-METHOD/blob/main/docs/start/install-bmad.md),
[how BMad works](https://github.com/bmad-code-org/BMAD-METHOD/blob/main/docs/start/how-bmad-works.md),
[customize](https://github.com/bmad-code-org/BMAD-METHOD/blob/main/docs/customize/customize-bmad.md),
[configuration](https://github.com/bmad-code-org/BMAD-METHOD/blob/main/docs/reference/configuration.md),
[project context](https://github.com/bmad-code-org/BMAD-METHOD/blob/main/docs/existing-codebases/set-and-maintain-project-context.md).

## How the pieces fit

| BMAD mechanism | What this template puts there |
|---|---|
| `AGENTS.md`, maintained by `bmad-project-context` between `<!-- bmad:context -->` markers | AI Workbench rules live **above** the markers, so BMAD refreshes never touch them. The markers are pre-placed, empty. |
| `CLAUDE.md` importing `@AGENTS.md` (BMAD's recommended one-line import) | Already present, plus Claude-specific notes |
| `_bmad/custom/rules.toml`: team `[[rules]]` with `persistent_facts` | Loads [`../agent-brief.md`](../agent-brief.md) into every BMAD agent and workflow session, and adds role checklists for Winston, Sofia, Amelia, and `bmad-build*` |
| `_bmad-output/` ticket tree (initiative, epic, story) | Committed with the code (`code/`-style Git storage, not LFS) |

BMAD's installer and `bmad setup` preserve `_bmad/custom/`, so you can add this template's rules
before or after installing BMAD.

## Recommended setup order

1. **Create the AI Workbench project first.** Follow [`BOOTSTRAP.md`](../../../BOOTSTRAP.md). BMAD
   does not register projects with AI Workbench, so don't let any tool `git clone` the repo first.
2. **Decide where the agents run:**
   - **On the host (recommended for planning):** BMAD needs Node.js 22+, npm, git, and `uv`, all on
     your machine. Run your coding tool in the project directory on the host.
   - **Inside the project container:** uncomment the BMAD prerequisites (and Claude Code, if
     wanted) in `postBuild.bash`, then rebuild. Planning artifacts land in `/project/_bmad-output/`,
     which is the same files as on the host.
3. **Install BMAD** from the project root, using one of these:
   ```bash
   npx bmad-method install -m method -t claude-code -y      # headless; add ,codex etc. for other tools
   ```
   or, inside Claude Code: `/plugin marketplace add bmad-code-org/bmad-plugins`, then
   `/plugin install bmad-core-tools@bmad` and `/plugin install bmad-method@bmad`.
4. **Run `/bmad setup`** in your coding tool's chat. It writes `_bmad/config.toml` and keeps
   `_bmad/custom/`. Accept `monorepo` topology unless you split repos.
5. **Run `bmad-project-context`** and choose the **Adopt** intent. It treats the existing `AGENTS.md`
   as a baseline and writes its verified block between the markers. Approve the block. The
   AI Workbench rules stay outside it.
6. **Verify the rules loaded.** Ask `bmad`: "What persistent facts does Winston load?" Or ask
   `bmad-customize` to check the merged configuration. It needs `uv` on PATH.
7. **Commit** `_bmad/` (except `*.user.toml`, which is gitignored), `AGENTS.md`, and
   `_bmad-output/`. BMAD builds expect a clean working tree on a branch that matches the epic. In
   AI Workbench, create that branch with `nvwb-cli create branch` or in a terminal, and keep
   Git operations on one side (see 08-git).

## How each BMAD activity maps to AI Workbench

| BMAD activity and agent | AI Workbench-specific expectations |
|---|---|
| **Clarify** (Mary) | Capture hardware realities early: GPU type and count, local vs remote location, data size and where it lives. These constrain everything downstream. |
| **Plan: architecture** (Winston) | Settle the environment: base image and CUDA version, packages, GPU split between the project container and compose services, mounts, secrets, apps, compose services. Use [architecture-checklist.md](architecture-checklist.md). |
| **Plan: stories** (Sofia) | Each story lists its environment delta and required follow-up (rebuild, restart, or compose restart), plus any human-in-the-loop (`hitl`) step such as entering a secret or creating a host mount source. Use [story-checklist.md](story-checklist.md). |
| **Build and verify** (Amelia, `bmad-build`) | Declare dependencies in the build files only. Lint, then state the follow-up. In host mode, rebuild and verify state with the CLI. In container mode, hand the rebuild to the user. Use [dev-checklist.md](dev-checklist.md). |
| **Learn and adjust** (retrospective) | Record environment pitfalls with `bmad-project-context` (intent: **Record**), so they enter `AGENTS.md`'s block from observed evidence. |

## BMAD v6.12 (legacy) users

v6 used different mechanisms (for example `project-context.md` from `bmad-generate-project-context`),
and this template's v6 behavior is **not verified**. The portable part is `AGENTS.md` and
`docs/nvwb/agent-brief.md`. Point your v6 project context at them. When you upgrade to v7,
`bmad-project-context` offers to absorb an existing `project-context.md`, and `/bmad setup`
proposes a v6-to-v7 migration. Back up `_bmad/` and `_bmad-output/` first.

## Security notes from BMAD's docs

BMAD skills run Python from `_bmad/scripts/` (via `uv run`), and files under `_bmad/custom/` can
add activation steps that run with your coding tool's permissions. Review changes to `_bmad/custom/`
like code. In the container, the project's Claude Code hooks and sandbox still apply.
