---
name: nvwb-host
description: Use when driving NVIDIA AI Workbench from the host machine with the nvwb-cli binary - creating or cloning projects, building containers, starting/stopping apps, setting env vars, secrets, mounts or GPUs, compose up/down, or diagnosing a failed build. Applies when ~/.nvwb/bin/nvwb-cli exists and you are not inside a project container.
---

# Driving AI Workbench from the host

Follow NVIDIA's documented convention for scripts and agents
(https://docs.nvidia.com/ai-workbench/how-to/cli/cli-scripting). Full detail: `docs/nvwb/07-cli-for-agents.md`.

## Calling convention
- Call `~/.nvwb/bin/nvwb-cli` directly, never the interactive `nvwb` wrapper. On Windows, run it
  inside WSL: `wsl -d NVIDIA-Workbench -u workbench -- /home/workbench/.nvwb/bin/nvwb-cli ...`.
- Never use `activate`, `deactivate`, `open`, or `close`. Pass `-c <context>` and
  `-p <ABSOLUTE project path>` instead (never the project name).
- Add `-o json` to anything you parse. Errors are `{"error","detail"}` with exit code 1. Lists
  return `{"result":[...]}`, `status` returns `{"result":{...}}`, and create/clone return
  `{"messages":[...]}`.
- Prefer the helpers: `source scripts/nvwb/lib.sh` (`nvwb_build_state`, `nvwb_run_state`,
  `nvwb_wait_for_build`, `nvwb_set_secrets_from_env`, ...), `scripts/nvwb/status.sh`,
  `scripts/nvwb/bootstrap.sh`.

## State machine: check `status` first
- BuildState: `NO_BUILD`, `BUILDING`, `BUILD_COMPLETE`, `BUILD_ERROR`. RunState:
  `CONTAINER_NOT_CREATED`, `RUNNING`, `STOPPED`.
- `start <app>` needs `BUILD_COMPLETE` **and** every secret configured. Pass `--no-browser`.
- Changing env vars, secrets, or mounts needs `STOPPED` or `CONTAINER_NOT_CREATED`.
- `delete project` needs the container stopped.

## Workflow
1. `scripts/nvwb/status.sh` to see the mode, state, and runtime folder.
2. Make file changes, then run `scripts/nvwb/lint.sh`. Validate the spec with
   `nvwb-cli validate project-spec -c C -p P` (it doesn't catch everything).
3. Apply the change: rebuild (`build`, or `build --full-build` for a clean rebuild) or restart
   (`stop --container` then `start`).
4. For a build error, read `build-output.error` in the runtime folder that status.sh prints.
   Optionally run `internal build-assistant start|status`, review its diff, then
   `internal build-assistant acknowledge` and rebuild.
5. Secret values: pipe from `NVWB_SECRET_<NAME>` with
   `printf '%s' "$V" | nvwb-cli create environment-variable NAME - --is-sensitive -c C -p P`.
   Never put a value on the command line and never ask for it in chat.

## Require explicit user approval
Installing AI Workbench (sudo plus the NVIDIA EULA), `delete project`, `delete mount` (deletes
volume data), `discard`, `pull --reset-to-remote`, `publish`, `push`, `connect integration`,
`create share-url`.
