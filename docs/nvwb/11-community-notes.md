# 11: Community and field notes

These notes are **not in NVIDIA's official documentation**, or appear only in example material.
Each says where it came from. Official docs win on any conflict.

## From NVIDIA's reference sandbox repo (`nv-twhitehouse/nvwb-claude`)

NVIDIA's Claude sandboxing quickstart links to this repository as its "template repository". It is
a personal GitHub account, not an official NVIDIA product page. Its
`skills/ai-workbench-container/references/config-files.md` adds rules the main docs don't state:

- **No inline comments in `requirements.txt` or `apt.txt`.** They break installs. Comments on
  their own line are tolerated but discouraged.
- **No `--index-url`/`--extra-index-url` in `requirements.txt`.** Install custom-index packages,
  such as PyTorch CUDA wheels, in `preBuild.bash`.
- **Don't add comments to `spec.yaml` or `variables.env`.** AI Workbench rewrites both.
- `postBuild.bash` can use **`$NVWB_UID` and `$NVWB_GID`** for `chown`. These are undocumented on
  the official pages, so check they're set before relying on them, and fall back to `workbench`.
- Build scripts should be executable.

## Practices this template adopts (general container and ML experience)

- **Pin versions** in `requirements.txt`. NVIDIA notes that a committed project "just works" later
  unless dependencies are not "pinned appropriately".
- **Cache in volumes, not layers or the repo.** Point `HF_HOME`, `TORCH_HOME`, and `PIP_CACHE_DIR`
  (in `variables.env`) at a volume mount such as `/cache/`. That keeps re-downloads off
  container restarts and keeps multi-GB files out of Git LFS. See
  [`examples/volume-cache.md`](examples/volume-cache.md).
- **Give inference to compose and development to the project container.** With NIMs or other
  model servers, set the project container's `gpu.requested` to 0 and pin services to GPUs with
  `device_ids`. This avoids the most common "stack won't start" GPU conflict.
- **Keep `start_command` non-blocking** with `nohup ... > /tmp/app.log 2>&1 &` when the server
  doesn't daemonize. Make `stop_command` precise (`pkill -f '^python3 app.py'`, not `pkill python`).
- **Commit before every agent session and before every rebuild.** The environment is code, and a
  clean baseline makes "what changed the build?" a single diff.
- **Use small base images.** `python-basic` builds and starts far faster than `pytorch`. Install
  only the framework you need, pinned to a CUDA build that matches your drivers.
- **On Windows, remember all GPUs are passed through** whenever any are requested. Don't rely on
  GPU isolation there.
- **Treat `nvwb-cli --help` as current truth.** The CLI is evolving: `update script` is deprecated
  in favor of `edit script`, and `internal` commands may change.
