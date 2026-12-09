# 03: The container environment

Sources: [environments overview](https://docs.nvidia.com/ai-workbench/how-to/environments/environments-overview),
[package management](https://docs.nvidia.com/ai-workbench/how-to/environments/package-management),
[preBuild](https://docs.nvidia.com/ai-workbench/how-to/environments/prebuild-script),
[postBuild](https://docs.nvidia.com/ai-workbench/how-to/environments/postbuild-script),
[onStart](https://docs.nvidia.com/ai-workbench/how-to/environments/onstart-script),
[base environments](https://docs.nvidia.com/ai-workbench/reference/projects/base-environments),
[custom container](https://docs.nvidia.com/ai-workbench/how-to/use-custom-container).

## Choosing a base image

NVIDIA's default images on NGC all include Python and JupyterLab:

| Image (`nvcr.io/nvidia/ai-workbench/...`) | Contents |
|---|---|
| `python-basic` | Python, JupyterLab |
| `python-cuda117` / `python-cuda120` / `python-cuda122` | + CUDA toolkit |
| `pytorch` | + PyTorch, TensorBoard (large: about 24 to 36 GB on disk) |
| RAPIDS notebooks (`nvcr.io/nvidia/rapidsai/notebooks`) | RAPIDS with CUDA 12.0 |

Get the current tags with `nvwb-cli list bases -c <ctx> -o json`. Pick the smallest image that
works, and match its CUDA version to the oldest driver you need to support.

### Bring your own container (BYOC)

The image must be **Debian-based**, carry `com.nvidia.workbench.*` **Docker labels**, and come
from a supported registry. Supported: `nvcr.io`, public `docker.io`, `ghcr.io`, GitLab and
self-hosted GitLab registries. **Private Docker Hub repos are not supported.**
Required labels:

```dockerfile
LABEL com.nvidia.workbench.name="..."
LABEL com.nvidia.workbench.description="..."
LABEL com.nvidia.workbench.schema-version="v2"
LABEL com.nvidia.workbench.image-version="1.0.0"
LABEL com.nvidia.workbench.cuda-version="12.2"   # "" if no CUDA
```

Recommended: `os`, `os-distro`, `os-distro-release`, `programming-languages`, and
`package-manager.<name>.binary`. The package-manager labels are needed for `apt.txt` and
`requirements.txt` installs and for the package UI. For conda or a venv, add
`package-manager-environment.type`/`.target`. To make in-image apps launchable, add
`application.<name>.*`. The full list is on the base-environments page.

## Adding packages

| Need | Do this | Applies on |
|---|---|---|
| Python package | Add a line to `requirements.txt` (pin versions) | rebuild |
| Debian package | Add a line to `apt.txt` | rebuild |
| Package from a custom index (such as CUDA-specific torch wheels) | `pip install ... --index-url ...` in **`preBuild.bash`** | rebuild |
| Package from Git or a URL | `pip install git+https://...` in a build script | rebuild |
| Quick try in a running container (host mode) | `nvwb-cli add package ...` installs live **and** updates the files | live now, permanent after rebuild |

Rules:

- One entry per line. **No inline comments** in `requirements.txt` or `apt.txt`; they break
  installs (community guidance). Don't use `--index-url`/`--extra-index-url` in `requirements.txt`.
- Removing a line does **not** uninstall the package from a running container. Rebuild to get a
  clean environment.
- Starting a container whose dependencies changed **triggers a rebuild automatically**.
- **In container mode, never run `pip install`/`apt install` directly.** The change disappears at
  the next stop and makes the environment unreproducible. Edit the files and ask the user to rebuild.

## Build scripts: `preBuild.bash` and `postBuild.bash`

Both run as the container user **with passwordless `sudo`**, and their changes are baked into
the image. Both run in an **isolated build context**:

| Cannot access | Can access |
|---|---|
| `/project/` and any file in the repo | apt, pip, conda |
| `variables.env` values | network sources: GitHub, PyPI, any URL |
| data or models in the project | variables you define inside the script |
| | (`postBuild` only) packages from `apt.txt` and `requirements.txt` |

These fail:

```bash
cp /project/my-config.yaml /opt/app/     # /project does not exist at build time
pip install /project/my-package/         # not in the build context
echo $MY_VAR_FROM_VARIABLES_ENV          # not set at build time
```

Use `preBuild.bash` for apt repos and keys, toolchains (`build-essential`, `cmake`), custom pip
indexes, locale fixes, and directories later steps need. Use `postBuild.bash` for IDE servers and
extensions (to persist VS Code or Cursor servers), JupyterLab extensions and kernels, tools built
from source, **creating and `chown`ing mount targets**, and image cleanup (`apt-get clean`,
`rm -rf /var/lib/apt/lists/*`, `pip cache purge`).

NVIDIA's best practices: begin with `set -e`, use absolute paths, comment non-obvious steps, clean
up temp files, and test commands by hand in a container before you script them.

To install **local packages from the repo**, use `onStart.bash` (for example,
`pip install --user -e /project/code`), or design them to install from an external source at
build time.

## Startup script: `onStart.bash` (release 2026.06.5+)

- Runs at **every container start**, after the base image entrypoint, as the project user with
  **temporary passwordless `sudo`**. `sudo` is removed when the script exits.
- **Can** read the mounted project. Changes are **not** baked into the image.
- Must **finish**. Never run a foreground service in it; start long-lived services in the
  background. A failure or long-running command blocks startup and shows as an error or timeout.
- Must be **idempotent** (`mkdir -p`, check before you copy).
- Don't install packages here. It slows every start and drifts over time. Put repeatable image
  changes in the build scripts.
- Editing it needs a **restart**, not a rebuild. Existing projects may need **one** rebuild to pick up the
  new entrypoint before `onStart.bash` runs at all.
- CLI: `nvwb-cli edit script onStart.bash`. `edit script` also accepts `preLanguage.bash`, which
  is not otherwise documented.

## Updating the base image

`nvwb-cli update base` moves the project to the latest tag of its base environment and rewrites
`environment.base`. AI Workbench notifies you when a default base image is updated, which NVIDIA
does for high and critical CVEs. Under NVIDIA's shared security model, applying those updates is
the user's responsibility.
