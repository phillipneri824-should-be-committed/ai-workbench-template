# 02: `.project/spec.yaml`

Sources: [spec reference](https://docs.nvidia.com/ai-workbench/reference/projects/spec),
[understanding the spec](https://docs.nvidia.com/ai-workbench/concepts/understand-project-specification),
[work with any Git repository](https://docs.nvidia.com/ai-workbench/how-to/convert-repo).

AI Workbench **cannot manage a repository without a valid spec file**, and it both reads and writes
the file. The schema version is `specVersion: v2`.

## Editing rules for agents

- **Edit as little as possible.** Use the Desktop App or CLI for runtime settings such as GPUs,
  mounts, env vars, secrets, and apps. Those tools also update related state.
- **No YAML comments.** AI Workbench rewrites the file, so comments are lost. This is community
  guidance; see 11-community-notes.
- **Don't hand-edit `environment.base`.** It is filled in from the base image's labels and is
  **overwritten when the base environment version is updated** (`nvwb-cli update base`).
- Validate after editing: `nvwb-cli validate project-spec -c <ctx> -p <path>`. NVIDIA warns that
  validation "does not catch all errors". The most reliable test is to push the repo and clone it
  with AI Workbench.
- A broken spec is recoverable: use Git to discard the edit.

## Four sections

| Section | Purpose | Change needs |
|---|---|---|
| `meta` | Identity: `name`, `image` (local image name, `project-<name>`), `description`, `labels`, `createdOn` (RFC 3339), `defaultBranch` | rename: edit and probably rebuild |
| `layout` | Maps directories to storage: `git`, `gitlfs`, `gitignore`. Reconciled with `.gitattributes`/`.gitignore`. | rebuild |
| `environment` | Build: `environment.base` (registry, image, CUDA version, apps in the image, package managers, user). Optionally a compose file path. | rebuild |
| `execution` | Runtime: `apps` (custom apps), `resources` (GPUs, shared memory), `secrets` (names only), `mounts` | restart |

## Minimal valid spec (from NVIDIA's "convert a repo" guide)

```yaml
specVersion: v2
specMinorVersion: 2
meta:
  name: my-project-name              # lowercase alphanumeric + hyphens
  image: project-my-project-name     # convention: project-<name>
  description: My project
  createdOn: "2025-11-15T12:00:00Z"
  defaultBranch: main
  labels: []
layout:
  - {path: code/, type: code, storage: git}
  - {path: models/, type: models, storage: gitlfs}
  - {path: data/, type: data, storage: gitlfs}
  - {path: data/scratch/, type: data, storage: gitignore}
environment:
  base:
    registry: nvcr.io
    image: nvidia/ai-workbench/python-basic:1.0.8
    name: Python Basic
    description: A Python environment with JupyterLab
    os: linux
    os_distro: ubuntu          # must match the real base image
    os_distro_release: "22.04" # must match the real base image
    schema_version: v2
execution:
  mounts:
    - {type: project, target: /project/, description: Project directory, options: rw}
```

(Comments here are for explanation only. Don't put comments in the real file.)

**Base image tags change.** Before choosing one, list the current images with
`nvwb-cli list bases -c <ctx> -o json` or browse NGC (`catalog.ngc.nvidia.com`, search
"workbench"). Creating the project with `nvwb-cli create project --base-environment-id <Id>` lets
AI Workbench write a correct `environment.base` for you. `scripts/nvwb/bootstrap.sh` does this.

## Key fields

### `environment.base`

| Field | Notes |
|---|---|
| `registry`, `image` | `image` includes namespace and tag but **not** the registry. |
| `cuda_version` | **Required if CUDA is present.** AI Workbench uses it to check driver compatibility. If it is wrong, GPU allocation may fail without a clear warning. |
| `os_distro`, `os_distro_release` | Must match the actual image. |
| `apps` | Apps built into the image, such as JupyterLab and TensorBoard. Overwritten when the base is updated. |
| `package_managers` | `name`, `binary_path`, `installed_packages`. The Desktop App package widget needs this. |
| `package_manager_environment` | `name`/`target` of a conda env or venv to activate before installs and app starts |
| `user_info` | `uid`/`gid`/`username` of an existing image user to preserve. By default AI Workbench provisions `workbench` with UID/GID 1000. |
| `entrypoint_script` | Base image entrypoint to preserve. It runs before `onStart.bash`. |

### `execution`

```yaml
execution:
  apps: []                     # custom apps, see 05-apps-and-proxy.md
  resources:
    gpu:
      requested: 1             # 0-8
    sharedMemoryMB: 2048       # /dev/shm, set it when using more than 1 GPU
  secrets:
    - variable: NVIDIA_API_KEY # name only; the value is stored per host
      description: NVIDIA API key
  mounts:
    - {type: project, target: /project/, description: project directory, options: rw}
    - {type: volume, target: /cache/, description: Model cache, options: volumeName=my-project-cache}
```

- Mount `type`: `project` (exactly one, target `/project/`), `host`, `volume`, `tmp`. NVIDIA spells
  the last one `temp` in some places. Targets are absolute, end with `/`, and are **never under
  `/project/`**. `options`: `rw`, `ro` (host and volume), `volumeName=<name>` (volume).
- Host mount **source paths are not in the spec**. Each user configures them per host.

## Doc discrepancies

- `layout[].type` is listed as `code|data|model` in the field table, but every example uses
  `models`. This template follows the examples.
- The compose file path field appears as `environment.compose_file_path` (concept pages) and as
  `environment:compose-file-path` (compose reference). Avoid the field entirely by putting the
  compose file at the repo root or in `deploy/`, which AI Workbench searches by default.
- The mount type for temporary storage is `tmp` in the spec reference, `TMP` in the CLI, and
  "temp" in prose.
