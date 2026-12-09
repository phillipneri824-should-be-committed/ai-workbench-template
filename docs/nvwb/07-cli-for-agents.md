# 07: Driving AI Workbench from an agent (host mode)

Sources: [CLI overview](https://docs.nvidia.com/ai-workbench/how-to/cli/cli-overview),
[CLI for scripts and agents](https://docs.nvidia.com/ai-workbench/how-to/cli/cli-scripting),
[setting up an agent skill](https://docs.nvidia.com/ai-workbench/how-to/cli/cli-agents),
[CLI reference](https://docs.nvidia.com/ai-workbench/reference/user-interface/cli).

NVIDIA documents this calling convention specifically for scripts and agents. Follow it exactly.

## The five rules

1. **Call the binary, not the wrapper.** Use `~/.nvwb/bin/nvwb-cli`. `nvwb` is a bash function
   sourced from `.bashrc` that only exists in interactive shells. On Windows, run
   `wsl -d NVIDIA-Workbench -u workbench -- /home/workbench/.nvwb/bin/nvwb-cli ...`.
2. **Never use `activate`, `deactivate`, `open`, or `close`.** They set shell state for humans.
   Instead pass `-c <context>` and `-p <absolute project path>` on every call that needs them.
   `-c` does **not** start the location. It must already be running. To start it, use
   `nvwb-cli internal ensure-context-ready <ctx>`.
3. **Use `-o json` for anything you parse.** Output is identical whether or not it is piped, and
   table output is not parseable. `-o jsonl` is one minified line, not a stream.
4. **Use the absolute path, never the name.** The registered name comes from `spec.yaml` and can
   differ from the directory.
5. **Check `status` before you act.** Commands have state preconditions.

```bash
NVWB="$HOME/.nvwb/bin/nvwb-cli"; CTX=local; P=/home/me/nvidia-workbench/my-project
$NVWB list contexts -o json                    # targets AI Workbench itself: no -c or -p
$NVWB list projects -c "$CTX" -o json          # targets a location: -c only
$NVWB status -c "$CTX" -p "$P" -o json         # targets a project: -c and -p
```

`scripts/nvwb/lib.sh` wraps all of this. Source it rather than reimplementing it.

## JSON response shapes

| Shape | Returned by |
|---|---|
| `{"result": [...]}` | list and query commands (always an array) |
| `{"result": {...}}` | `status` |
| `{"messages": [{"message","detail"}...]}` | `create project`, `clone project`. The path appears only inside message text, so reuse the `--projectPath` you passed. |
| `{"error": "...", "detail": "..."}` + **exit 1** | every failure, every command |

## State machine

`result.Environment.BuildState`: `NO_BUILD`, `BUILDING`, `BUILD_COMPLETE`, `BUILD_ERROR`.
`result.Environment.RunState`: `CONTAINER_NOT_CREATED`, `RUNNING`, `STOPPED`.

| Operation | Precondition |
|---|---|
| `build` | any (rebuilds if already built). `--full-build` forces a clean build, `--stop` cancels. |
| `start <app>` | `BUILD_COMPLETE` **and every secret configured**. Use `--container` to start only the container and `--no-browser` from agents. |
| `stop <app>` | `RUNNING`. `--container` stops the container even if other apps are running. |
| add or remove env vars, mounts, secrets | `STOPPED` or `CONTAINER_NOT_CREATED` |
| `delete project` | `STOPPED` or `CONTAINER_NOT_CREATED` (local only; the remote repo survives) |

Useful `status` fields: `result.Path`, `result.Name`, `result.ContainerName`,
`result.Applications[].name`, `.info.runState` (`NOT_RUNNING`/`RUNNING`), `.info.url`,
`result.RepoState.CommitsAhead`/`CommitsBehind`, `result.CurrentGitBranch.Name`,
`result.Resources.GPUsRequested`.

## Command map (run `<cmd> --help` for flags)

- **Projects:** `create project <name> --base-environment-id <Id> | --base-url <url> --projectPath <abs>`,
  `clone project <url> --projectPath <abs>`, `delete project`, `status`, `build`, `start`, `stop`,
  `attach` (interactive shell; humans only), `validate project-spec`.
- **Lists:** `list contexts|projects|bases|apps|built-in-apps|mounts|resources|environment-variables|secrets|packages|branches|integrations`.
- **Config:** `create|update|delete environment-variable` (`-` reads the value from stdin, and
  `--is-sensitive` makes it a secret), `create|delete secret`, `configure secrets`, `create|delete mount`,
  `configure mounts`, `update resources`, `create|delete app`, `add|remove package`
  (installs live if the container is running), `update base`, `edit script <name>`, `edit file`.
- **Git:** `commit -m` (stages **all** changes; `--undo` reverts the last commit), `history -n`,
  `discard`, `create branch [--carry]`, `switch-branch`, `merge`, `delete branch`,
  `list branches`, `fetch`, `pull [--reset-to-remote]`, `push`, `publish` (first push to a new remote).
- **Compose (Docker only):** `compose up [--profile] | down | status | logs`.
- **Locations:** `create context` (local: `localhost`, remote: host and SSH options, Brev: `--brev`),
  `update context` (must be stopped), `delete context`.
- **Integrations:** `connect integration <name> [-]` (token via stdin), `disconnect integration`.
  `create integration` and `update integration` are interactive only.
- **Support:** `version`, `support create-bundle --context <ctx>` (a zip of logs; review it for
  secrets before sharing).
- **Internal, power-user:** `internal build-assistant start|status|stop|gate|acknowledge|models|config`,
  `internal ensure-context-ready|shutdown-context|open-tunnels <ctx>`,
  `internal get-git-author-config|set-git-author-config`.

## Canonical agent loop

```bash
source scripts/nvwb/lib.sh               # NVWB_CTX / NVWB_PROJECT default to local and the repo root
nvwb_require_ready                       # binary present, jq present, context running
case "$(nvwb_build_state)" in
  NO_BUILD|BUILD_ERROR) nvwb build -c "$NVWB_CTX" -p "$NVWB_PROJECT"; nvwb_wait_for_build ;;
esac
nvwb_unconfigured_secrets                # prints secret names without values (needs a human or vault)
nvwb start "$(nvwb_first_app)" -c "$NVWB_CTX" -p "$NVWB_PROJECT" --no-browser
```

If the build fails: read `build-output.error` (see 10-troubleshooting) and fix the file. Or, if
the user has configured NVIDIA Endpoints, run the build assistant:
`internal build-assistant start`, then `status`, then **review the diff**, then `acknowledge`,
then `build`. The assistant only edits `preBuild.bash`/`postBuild.bash`, and package changes go
through AI Workbench tools. A build stays gated until the changes are acknowledged.

## What an agent must not do without explicit user approval

- Install or uninstall AI Workbench (it needs `sudo` and **acceptance of the NVIDIA EULA**).
- `delete project`, `delete mount` (volume data is lost), `pull --reset-to-remote`, `discard`.
- `publish` or `push` to a remote, `connect integration`, or anything that sends credentials.
- `create share-url` (it exposes a running app to anyone with the link for 48 hours).
