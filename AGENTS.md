# AGENTS.md: NVIDIA AI Workbench project

This repository is an **NVIDIA AI Workbench project**: a Git repository that AI Workbench manages
through `.project/spec.yaml` and a fixed set of build and runtime files. Your code runs in a project
container that AI Workbench builds and starts. AI Workbench reads these rules, and so should you.

Detailed, sourced reference lives in [`docs/nvwb/`](docs/nvwb/README.md). Read the page that matches
your task before you change anything listed in the table below.

## 1. Find out where you are running

Check your execution mode before acting. It decides which tools you may use.

| Mode | How to detect | What you can do |
|---|---|---|
| **Host** | `~/.nvwb/bin/nvwb-cli` exists and `/project/.project/spec.yaml` does not | Drive AI Workbench with the CLI binary. See [`docs/nvwb/07-cli-for-agents.md`](docs/nvwb/07-cli-for-agents.md). |
| **Container** | `/project/.project/spec.yaml` exists (you are inside the project container) | Edit files only. You cannot run `nvwb`, have no `sudo`, and cannot rebuild, restart, or add mounts. Tell the user what to do instead. |
| **Detached** | Neither | You are editing a checkout that AI Workbench does not manage (CI, a plain clone). Edit files, run `scripts/nvwb/lint.sh`, and do not try to build. |

`scripts/nvwb/status.sh` prints the mode and, on a host, the project's build and run state.

## 2. Hard rules

1. **Never `git clone` or `git init` this project outside AI Workbench.** AI Workbench must
   create or clone it, or it is not registered and cannot be opened. Use
   `nvwb-cli clone project` or the Desktop App. Ordinary `git commit`, `branch`, and `push` in an existing
   project are fine.
2. **Install packages through the project files, never ad hoc.** Python packages go in `requirements.txt`,
   Debian packages in `apt.txt`, and everything else in `preBuild.bash` or `postBuild.bash`. Anything
   installed by hand in a running container is lost when the container stops. AI Workbench removes the
   container on every stop.
3. **Build scripts cannot see the project.** `preBuild.bash` and `postBuild.bash` run in an isolated
   build context: no `/project/`, no `variables.env`, no project files. Fetch from external sources
   only. Use `onStart.bash` for anything that needs the mounted project.
4. **Never put secret values in the repository.** Declare a secret's *name* in
   `execution.secrets` in `spec.yaml`. Its value is set per host and stored outside the repo. Never
   print, echo, log, or `env`-dump secret variables. `variables.env` is for non-sensitive values only.
5. **Mount targets are absolute paths outside `/project/`.** There is exactly one `project`
   mount, and its target is `/project/`.
6. **Edit `spec.yaml` minimally and without comments.** AI Workbench reads and rewrites it, so
   comments are lost. Manual edits to `environment.base` are overwritten when the base environment
   is updated. Prefer the CLI or Desktop App for runtime settings: GPUs, mounts, env vars, secrets.
7. **Say what each change requires.** After editing an environment file, tell the user whether the
   change needs a rebuild, a restart, or a compose restart. Use the table below.
8. **Finish Git workflows where you started them.** If you start a rebase, merge, or stash in the
   terminal, finish it there. AI Workbench's managed Git ignores the terminal's staging index.

## 3. What each file does and what a change requires

| File | Purpose | After you edit it |
|---|---|---|
| `.project/spec.yaml` | Project metadata, layout, base image, apps, GPUs, mounts, secret names | `environment`/`layout`: **rebuild**. `execution` (apps, GPUs, mounts, secrets): **restart**. |
| `requirements.txt` | pip packages, one per line, no inline comments, no `--index-url` | **Rebuild** |
| `apt.txt` | Debian packages, one per line, no inline comments | **Rebuild** |
| `preBuild.bash` | Build step before package install (repos, keys, toolchains, custom indexes) | **Rebuild** |
| `postBuild.bash` | Build step after package install (IDE servers, extensions, tools, chown) | **Rebuild** |
| `onStart.bash` | Runs at every container start as the project user, with temporary `sudo` | **Restart** (stop, then start) |
| `variables.env` | Non-sensitive `KEY=VALUE` runtime variables (no hyphens in keys) | **Restart** |
| `compose.yaml` (root or `deploy/`) | Optional multi-container services | **Compose restart** |
| `.gitattributes` / `.gitignore` | LFS for `data/**` and `models/**`; `data/scratch/` ignored | Commit |

Build order: base image, then `preBuild.bash`, then `apt.txt` and `requirements.txt`, then
`postBuild.bash`. `onStart.bash` runs later, at each container start.

## 4. Directory layout

- `code/`: source code (Git).
- `data/`: datasets (Git LFS). `data/scratch/` is ignored by Git and never committed.
- `models/`: model artifacts (Git LFS). Free LFS quotas are small (GitHub: 1 GB). Keep large or
  regenerable artifacts in a mount, not the repo.
- `docs/nvwb/`: AI Workbench reference for agents. `scripts/nvwb/`: host-side helpers.
- `_bmad/`, `_bmad-output/`: BMAD Method config and planning artifacts (if installed).
  See [`docs/nvwb/bmad/README.md`](docs/nvwb/bmad/README.md).

## 5. Task routing

| You are asked to... | Read first |
|---|---|
| Set up AI Workbench or this project from scratch | [`BOOTSTRAP.md`](BOOTSTRAP.md) |
| Add or upgrade a dependency | [`docs/nvwb/03-environment.md`](docs/nvwb/03-environment.md) |
| Add an env var, secret, mount, or GPU | [`docs/nvwb/04-runtime.md`](docs/nvwb/04-runtime.md) |
| Add a web app, API, or dashboard | [`docs/nvwb/05-apps-and-proxy.md`](docs/nvwb/05-apps-and-proxy.md) |
| Add a database, vector store, NIM, or other service | [`docs/nvwb/06-compose.md`](docs/nvwb/06-compose.md) |
| Build, start, or check state from the host | [`docs/nvwb/07-cli-for-agents.md`](docs/nvwb/07-cli-for-agents.md) |
| Commit, branch, publish | [`docs/nvwb/08-git.md`](docs/nvwb/08-git.md) |
| Run a coding agent safely in the container | [`docs/nvwb/09-agent-sandboxing.md`](docs/nvwb/09-agent-sandboxing.md) |
| Fix a failed build or a container that won't start | [`docs/nvwb/10-troubleshooting.md`](docs/nvwb/10-troubleshooting.md) |

For anything not covered, query the official docs. Every page is available as Markdown at
`https://docs.nvidia.com/ai-workbench/<path>.md`, the index is at
`https://docs.nvidia.com/ai-workbench/llms.txt`, and an MCP server (configured in `.mcp.json`) is at
`https://docs.nvidia.com/ai-workbench/_mcp/server`. Trust the official docs over this file if they
disagree, and note the difference for the user.

## 6. Before you hand work back

- Run `scripts/nvwb/lint.sh` after changing any file in the table in section 3.
- State the required follow-up (rebuild, restart, or compose restart) and any secret or mount the
  user must configure on their host.
- Do not commit unless asked. AI Workbench commits all selected changes, so keep unrelated edits
  out of the working tree.

<!-- BMAD: `bmad-project-context` maintains the block between the markers below. Keep the
     AI Workbench rules above outside the markers so BMAD refreshes never touch them. -->
<!-- bmad:context -->
<!-- /bmad:context -->
