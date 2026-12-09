# 10: Troubleshooting

Sources: [logs and runtime files](https://docs.nvidia.com/ai-workbench/reference/troubleshooting/logging),
[build assistant](https://docs.nvidia.com/ai-workbench/how-to/ai-workbench-build-assistant),
[FAQ](https://docs.nvidia.com/ai-workbench/reference/faq), [Windows troubleshooting](https://docs.nvidia.com/ai-workbench/reference/troubleshooting/windows),
[error codes](https://docs.nvidia.com/ai-workbench/reference/error-codes), [support matrix](https://docs.nvidia.com/ai-workbench/reference/support-matrix).

Run `scripts/nvwb/status.sh` first. It prints the state and the paths below.

## Where to look

| What | Ubuntu / macOS | Windows |
|---|---|---|
| Service log | `~/.nvwb/logs/workbench.log` | `\\wsl$\NVIDIA-Workbench\home\workbench\.nvwb\logs\workbench.log` |
| CLI log | `~/.nvwb/logs/nvwb.log` | same folder |
| Desktop App log | Ubuntu `~/.config/NVIDIA/AI Workbench/logs/main.log`, macOS `~/Library/Application Support/NVIDIA/AI Workbench/logs/main.log` | `%LOCALAPPDATA%\NVIDIA Corporation\AI Workbench\logs\main.log` |
| Project runtime files | `~/.nvwb/project-runtime-info/<name>-<hash>/` (some pages say `~/.nvwb/runtime/<name>/`) | inside the WSL distro |

Project runtime folder contents: `Containerfile` (generated), `build-output.error`,
`build-output.success`, `build-output.building`, `cache/` (the build context), `mount/`,
`runtime-flags.json`, and `secrets.env`. **`secrets.env` holds secret values. Never print, upload,
or commit it.**

Error bundle: `nvwb-cli support create-bundle --context <ctx>`, or **Generate Error Report** in the
Desktop App tray menu (local only). NVIDIA warns bundles may still contain sensitive data, so
review them before sharing.

## Common failures

| Symptom | Likely cause | Fix |
|---|---|---|
| Build fails on `cp`/`pip install /project/...` | Build scripts can't see the repo | Fetch externally, or move the step to `onStart.bash` |
| Build fails on a `requirements.txt` line | Inline comment, `--index-url`, or an unpinned conflict | Remove the comment, move custom-index installs to `preBuild.bash`, pin versions |
| Variable empty in a build script | `variables.env` isn't loaded at build | Define it in the script |
| `start` refuses | Not `BUILD_COMPLETE`, or a secret is unset | Build, then set secrets (`create`/`update environment-variable ... --is-sensitive`) |
| Container won't start, GPU error | More GPUs requested than free, or held by another project or compose | Lower `gpu.requested`, stop the other project, or start with 0 |
| CUDA errors at runtime | Container CUDA newer than the host driver supports, or a wrong `cuda_version` | Update the host driver or pick an older CUDA image, and fix `cuda_version` |
| Startup times out or errors after an edit | `onStart.bash` failed or ran something in the foreground | Fix the script, background services, make it idempotent, restart |
| Web app 404 or broken assets | App ignores `PROXY_PREFIX` | Serve under the prefix or set `trim_prefix: true`, and bind `0.0.0.0` |
| App never turns "running" | `start_command` blocks, or the health check never returns 0 | Background the start, fix the health check, raise `timeout_seconds` |
| Mount permission denied | Target not pre-created or owned by the wrong user | `mkdir`/`chown` the target in `postBuild.bash` and rebuild |
| Can't add env var or mount from the CLI | Container is running | Stop the container first |
| Project missing from AI Workbench | Created with `git clone`/`git init` | Re-clone with `nvwb-cli clone project` |
| Compose commands fail | Podman runtime | Compose CLI commands need Docker |
| Push rejected | LFS quota exceeded | Move data to mounts, or raise the quota |
| Remote location won't activate after removing a device from NVIDIA Sync | Sync revoked its key | Remove the location and re-add it manually with your own SSH key |
| TLS failures behind a corporate proxy | Custom CA | Add the CA to the host store and restart AI Workbench (and Docker Desktop) |

## Build assistant

An AI helper that reads the build log, `spec.yaml`, and the environment files, and edits **only**
`preBuild.bash`/`postBuild.bash` (package changes go through AI Workbench tools). It uses free
NVIDIA Endpoints, which require the **Endpoints** integration with a key from build.nvidia.com.
That key is separate from the NGC key. It never rebuilds on its own. You must review and
**acknowledge** its changes before the next build. CLI: see 07-cli-for-agents.

## Getting help

NVIDIA Developer Forum: https://forums.developer.nvidia.com/c/ai-data-science/nvidia-ai-workbench/671
