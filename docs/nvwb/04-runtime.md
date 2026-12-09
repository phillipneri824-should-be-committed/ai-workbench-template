# 04: Runtime: env vars, secrets, mounts, GPUs

Sources: [runtime configuration reference](https://docs.nvidia.com/ai-workbench/reference/projects/runtime-configuration-reference),
[manage runtime settings](https://docs.nvidia.com/ai-workbench/how-to/environments/runtime-configuration),
[GPU configuration](https://docs.nvidia.com/ai-workbench/reference/projects/hardware-reference),
[CLI scripting](https://docs.nvidia.com/ai-workbench/how-to/cli/cli-scripting), [FAQ](https://docs.nvidia.com/ai-workbench/reference/faq).

All runtime settings apply when the container **starts**. To apply a change, stop and start the
project. No rebuild is needed. **In the CLI, adding or removing env vars, mounts, or secrets
requires the container to be `STOPPED` or `CONTAINER_NOT_CREATED`.**

## Environment variables

| Type | Key stored in | Value stored in | Travels with clone? |
|---|---|---|---|
| Non-sensitive | `variables.env` (repo) | `variables.env` (repo) | yes |
| Sensitive (secret) | `spec.yaml` `execution.secrets` (repo) | `secrets.env` in the project runtime folder on **each host** | key only. Each user or host enters the value. |

- Keys cannot contain hyphens. `variables.env` is `KEY=VALUE`, one per line.
- After a clone, unset secrets show an "Unconfigured Environment Variable" banner, and
  **`start` fails until every secret has a value**.
- Set a secret non-interactively without exposing it in arguments or history:

```bash
printf '%s' "$VALUE_FROM_VAULT" | ~/.nvwb/bin/nvwb-cli create environment-variable API_KEY - \
  --is-sensitive -c local -p /abs/path/to/project -o json
# change it later:  ... update environment-variable API_KEY - -c local -p ...
```

- In compose files, reference project vars and secrets as `${NAME}`. See 06-compose.
- **Agents must never** echo, print, `env`-dump, or log secret variables, or write their values
  to any file in the repo.

**Doc discrepancy:** one paragraph of the runtime reference says non-sensitive *values* are "never
committed" and live in the runtime folder. That contradicts the table on the same page and the rest
of the docs, which say `variables.env` (key and value) is versioned. Treat `variables.env` as
committed and public.

## Mounts

| Type | What it is | Use for | Contents travel? |
|---|---|---|---|
| `project` | The repo at `/project/` (exactly one) | code, configs | via Git |
| `host` | A host directory bound into the container | local datasets you don't want versioned (can be `ro`), data shared across projects | no. Source is set per host and **must exist before** you mount it. |
| `volume` | A runtime-managed persistent volume | caches (pip, HF, model downloads), DBs, intermediate artifacts | no. Survives stops and rebuilds on that host. |
| `tmp`/`temp` | tmpfs, wiped every start | scratch for huge numbers of throwaway files | no |

Rules:

- Targets are absolute paths outside `/project/`. Bad: `/project/data`.
- Pre-create host mount targets in `postBuild.bash` (`sudo mkdir -p /mnt/x && sudo chown workbench:workbench /mnt/x`)
  to avoid permission problems across hosts and runtimes.
- You cannot edit a host mount's target, only its source. To change a target, delete the mount and
  re-create it.
- **`delete mount` on a volume deletes its data.**
- When a clone includes host mounts, the user is prompted for source paths. On a remote, the source
  directory must first be created over SSH.
- CLI: `create mount` (types `PROJECT|HOST|VOLUME|TMP`), `configure mounts` (set host sources),
  `list mounts`, `delete mount`.

**In container mode you cannot add mounts.** Tell the user what to add: type, target, and purpose.

## GPUs

- `execution.resources.gpu.requested`: 0 to 8. With 0, the container runs CPU-only. Requesting more
  GPUs than are free means **the container will not start**. Reduce the request, stop another
  project, or start with 0.
- Set `sharedMemoryMB` (`/dev/shm`) when requesting more than one GPU (multi-GPU communication,
  PyTorch DataLoader workers).
- **Windows limitation:** requesting any GPU passes **all** GPUs into the container. Ubuntu passes
  exactly N.
- The image's CUDA version must be supported by the host driver, and `cuda_version` in the spec must
  be correct. AI Workbench does not validate driver compatibility for you.
- If the project container holds GPUs that compose services need, the compose stack fails to
  start. See 06-compose.
- CLI: `nvwb-cli update resources ...` (see `--help`) and `list resources`.
