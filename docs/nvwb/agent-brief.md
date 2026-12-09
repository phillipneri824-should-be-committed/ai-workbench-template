# AI Workbench facts for every agent session

Keep this page short: BMAD loads it into every agent and workflow session (`_bmad/custom/rules.toml`).
Full reference: `docs/nvwb/`. Rules: `AGENTS.md`.

- This repository is an NVIDIA AI Workbench project. `.project/spec.yaml` defines its container.
  AI Workbench builds the image, mounts this repository at `/project/`, and **removes the container
  on every stop**. Only the repo, the built image, and mounts persist.
- **Execution modes:** *host* (has `~/.nvwb/bin/nvwb-cli`: may build, start, and configure),
  *container* (has `/project/.project/spec.yaml`: file edits only, no sudo, no `nvwb`), or
  *detached* (neither: edit and lint only).
- **Dependencies are declared, never installed ad hoc:** `requirements.txt` (pip), `apt.txt` (apt),
  `preBuild.bash`/`postBuild.bash` (anything else). Build scripts cannot read `/project/` or
  `variables.env`. `onStart.bash` runs at each start and can read `/project/`.
- **Change impact:** build files and `spec.yaml` `environment`/`layout` need a **rebuild**.
  `variables.env`, `onStart.bash`, and `spec.yaml` `execution` (apps, GPUs, mounts, secrets) need a
  **restart**. `compose.yaml` needs a **compose restart**.
- **Secrets:** declare names in `execution.secrets`. Values live per host outside the repo. Never
  print, log, or commit them.
- **Storage:** `code/` is Git, `data/` and `models/` are Git LFS (small free quotas), and
  `data/scratch/` is ignored. Use volume or host mounts (targets outside `/project/`) for large or
  regenerable data and caches.
- **GPUs:** 0 to 8 per project container. The container image's CUDA version must be supported by
  the host driver. Compose services request GPUs per service.
- **Web apps** sit behind AI Workbench's proxy (port 10000). Apps must bind `0.0.0.0` and honor
  `PROXY_PREFIX`, or enable `trim_prefix`. Start commands must not block.
- **Never `git clone`/`git init` the project outside AI Workbench.** Managed Git commits all
  selected changes and ignores the terminal index. Finish terminal Git workflows in the terminal.
- **Planning implications** for architecture and stories: record the base image and CUDA version,
  GPU count, packages, mounts, secrets, apps or compose services, and the required follow-up
  (rebuild, restart, or compose restart) for each story. See `docs/nvwb/bmad/`.
