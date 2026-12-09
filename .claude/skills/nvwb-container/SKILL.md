---
name: nvwb-container
description: Use when working inside an NVIDIA AI Workbench project container - i.e. whenever /project/.project/spec.yaml exists. Enforces AI Workbench rules for dependencies, build scripts, secrets, mounts and the rebuild/restart a change requires.
user-invocable: false
---

# Working inside an AI Workbench project container

The repo is mounted at `/project`. The container is **deleted on every stop**. You run as
`workbench` **without sudo**, and the `nvwb` CLI is not available here.
Adapted from NVIDIA's in-container skill
(https://docs.nvidia.com/ai-workbench/quickstart/quickstart-claude-sandbox).

## Never
- `sudo`, `pip install`, `conda install`, `apt install` into the running container. The change is
  lost at the next stop and the project becomes unreproducible.
- Run `nvwb`/`nvwb-cli`, `docker`, or `podman`.
- Print, echo, log, or `env`-dump the secret variables listed under `execution.secrets` in
  `/project/.project/spec.yaml`, or read `secrets.env`.
- Edit `/project/.project/spec.yaml` without telling the user. Never add comments to it.
- Reference `/project` or `variables.env` values inside `preBuild.bash` or `postBuild.bash`.

## Instead
| You need | Do | Then tell the user |
|---|---|---|
| A Python package | add a pinned line to `requirements.txt` (no inline comment) | **rebuild** |
| A system package | add a line to `apt.txt` | **rebuild** |
| A custom-index or Git install, a tool, an IDE server | edit `preBuild.bash` or `postBuild.bash` | **rebuild** |
| A non-secret setting | add `KEY=VALUE` to `variables.env` | **restart** |
| A secret | ask the user to add it (name + value) in AI Workbench | restart |
| Persistent or large storage | ask the user to add a **volume** or **host mount** (target outside `/project/`) | restart |
| Startup initialization | edit `onStart.bash` (idempotent, non-blocking, no package installs) | **restart** |
| A new web app | add code, then ask the user to add the app (port, `PROXY_PREFIX`, health check) | restart |
| A compose service | edit `compose.yaml` | **compose restart** |

After any of these, run `scripts/nvwb/lint.sh` and state the required follow-up explicitly.
Background: `docs/nvwb/03-environment.md`, `04-runtime.md`, `05-apps-and-proxy.md`, `06-compose.md`.
