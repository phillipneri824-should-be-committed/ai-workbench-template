# 01: Core concepts

Sources: [introduction](https://docs.nvidia.com/ai-workbench/overview/introduction),
[project concept](https://docs.nvidia.com/ai-workbench/concepts/project-concept),
[project containers](https://docs.nvidia.com/ai-workbench/concepts/single-container-concept),
[locations](https://docs.nvidia.com/ai-workbench/concepts/location-concept),
[projects reference](https://docs.nvidia.com/ai-workbench/reference/projects/project-reference-overview),
[installation overview](https://docs.nvidia.com/ai-workbench/install/installation-overview),
[support matrix](https://docs.nvidia.com/ai-workbench/reference/support-matrix).

## The model in seven sentences

1. A **project** is a Git repository under AI Workbench management. Versioned configuration files
   in the repo define the container build, the runtime, and the project's UI (app launch buttons
   and similar).
2. A **location** is a machine with AI Workbench installed: `local` (after the full local install)
   or a **remote** Ubuntu machine reached over SSH. Locations are independent single hosts, not a
   cluster, and there is no Kubernetes.
3. The **Desktop App** is a UI, not a location. It runs on your laptop and talks to locations. The
   **CLI** (`nvwb`) has feature parity with it.
4. Each project builds one **project container** from a **base image** plus the build files.
   Optional **compose** services can run beside it on a shared network.
5. The repository lives on the host and is **mounted into the container at `/project/`**, so you
   can edit files with host tools or with tools in the container.
6. **The project container is removed every time you stop the project.** Anything not in the
   image, the repo, or a mount is lost. This is deliberate: it applies the latest runtime
   configuration and prevents stale state.
7. AI Workbench supplies what a repo cannot know, such as host architecture, per-user secrets,
   and host mount sources, so projects work on any location and for any user.

## Build time vs runtime

| | Build (produces the image) | Runtime (applied when the container starts) |
|---|---|---|
| Inputs | `spec.yaml` `environment` + `layout`, `preBuild.bash`, `apt.txt`, `requirements.txt`, `postBuild.bash` | `spec.yaml` `execution` (apps, GPUs, shared memory, mounts, secret keys), `variables.env`, secret values, `onStart.bash` |
| Apply a change with | **Rebuild** | **Restart** (stop, then start) |
| Sees `/project/`? | **No.** The build context holds only the containerfile, entrypoint, spec, and build files. | Yes |
| Privileges | Passwordless `sudo` | `onStart.bash` gets temporary `sudo`. Afterward the user is `workbench` **without** `sudo`. |

Build order: base image, then `preBuild.bash`, then package installation (`apt.txt`,
`requirements.txt`), then `postBuild.bash`, giving the finished image. At start: the generated
entrypoint runs the base image's entrypoint (if any), then `onStart.bash`, then removes `sudo`.

AI Workbench watches configuration files. Edits queue a rebuild or restart notification but take
effect only when you rebuild or restart.

## Where state lives

| What | Where | Versioned? |
|---|---|---|
| Project config | the repository (`.project/spec.yaml`, build files, `variables.env`) | Yes |
| Project inventory (which repos AI Workbench manages) | `~/.nvwb/inventory.json` on each location | No |
| Generated containerfile, entrypoint, build logs, `secrets.env` | project runtime folder on the host (see below) | No |
| Volume mount contents, compose service data | container runtime volumes on the host | No (back up separately) |
| Integrations, such as GitHub/GitLab tokens | OS keychain or secret service on the Desktop App machine | No |

**Doc discrepancies:** different pages give the runtime folder as `~/.nvwb/runtime/<PROJECT-NAME>/`
or `~/.nvwb/project-runtime-info/<PROJECT-NAME>-<HASH>/`. The troubleshooting and git
reference pages use the latter. When you look for logs or `secrets.env`, check both.

## Naming

- `meta.name` in `spec.yaml` is the project name. It is used for container naming, runtime
  paths, and the UI. Allowed characters: letters, numbers, `-`, `_`. It must be unique within a location.
- The directory on disk can differ from the name. A clone from someone else's namespace gets
  a prefix like `nvidia_my-project`. **Agents and scripts must identify projects by absolute path.**

## Install facts that matter to agents

- The Desktop App installs on your laptop, never on a remote. A **remote** is installed with the
  CLI over SSH, with NVIDIA Sync, or automatically by the Brev integration.
- Only the **full local install** gives you a usable local CLI. In remote-only mode the CLI is partial.
- On Windows the CLI lives in the `NVIDIA-Workbench` WSL distribution:
  `wsl -d NVIDIA-Workbench -u workbench -- /home/workbench/.nvwb/bin/nvwb-cli <args>`.
- Supported OSes (Desktop App and full local): Windows 11 (22631+), Windows 10 22H2, macOS 14+,
  Ubuntu 22.04/24.04/26.04. Remote install: Ubuntu 22.04/24.04/26.04 (JetPack 6.1 is "expected to work").
- RAM: 16 GB minimum, 32 GB recommended. Leave about 40 GB free disk for deep learning containers
  (the PyTorch base image is over 20 GB).
- AI Workbench itself needs no GPU. Its only GPU dependency is that **the container's CUDA version
  must be supported by the host driver**. On Ubuntu it can install a missing driver. On Windows
  you manage drivers yourself, with the NVIDIA App.
- Installing implies acceptance of the NVIDIA AI Product Agreement (EULA). **An agent must not
  accept the EULA (`--accept`) on the user's behalf without explicit instruction.**
