# BOOTSTRAP.md: agent runbook for setting up AI Workbench and this project

Follow the phases in order. Skip a phase only when its **check** passes. Steps marked
**[HUMAN]** need the user: privileges, a license acceptance, credentials, or a GUI. Ask; never
do them silently. Background is in `docs/nvwb/`. If anything here conflicts with
https://docs.nvidia.com/ai-workbench/, the official docs win.

---

## Phase 0: Establish context

1. Run `scripts/nvwb/status.sh`. It prints **mode**: `host`, `container`, or `detached`.
   - `container`: AI Workbench is already running this project. Stop here and work under
     `AGENTS.md`'s container-mode rules.
   - `host`: AI Workbench is installed here. Go to Phase 2.
   - `detached`: continue to Phase 1.
2. Ask the user, if not already known:
   - **Where will the project run?** This machine (needs the full local install) or a remote
     Ubuntu GPU machine, a "location".
   - **Which git host?** GitHub, GitLab, or self-hosted GitLab. AI Workbench supports private
     repos only on these.
   - **What hardware and workload?** GPU count, CUDA needs, large data or models. This picks the
     base image and mounts.
   - **Do they want BMAD Method?** If yes, Phase 5.

## Phase 1: Install AI Workbench [HUMAN-gated]

Installing **implies acceptance of the NVIDIA AI Product Agreement (EULA)** and needs admin
rights. Present the steps and let the user run them, or run them only after the user explicitly
says to proceed and has accepted the EULA.

**Laptop or desktop (Windows, macOS, Ubuntu):** the user installs the **Desktop App**
(https://docs.nvidia.com/ai-workbench/install/desktop-app-install). To develop locally, they then
click **Full Local Install** in the Location Manager and choose Docker or Podman. Notes:
- Windows uses WSL 2 (enable BIOS virtualization). The CLI then lives in the `NVIDIA-Workbench`
  distro. Windows GPU drivers are the user's job (NVIDIA App).
- Compose CLI commands need **Docker**, not Podman. Choose Docker if compose is planned.
- Leave about 40 GB free disk for deep-learning images. 16 GB RAM minimum, 32 GB recommended.
- On macOS and Ubuntu desktops, the CLI-only install from the remote steps below also works.

**Remote Ubuntu 22.04/24.04/26.04 machine** (run over SSH as a **non-root** user):

```bash
mkdir -p $HOME/.nvwb/bin && \
curl -L https://workbench.download.nvidia.com/stable/workbench-cli/$(curl -L -s https://workbench.download.nvidia.com/stable/workbench-cli/LATEST)/nvwb-cli-$(uname)-$(uname -m) --output $HOME/.nvwb/bin/nvwb-cli && \
chmod +x $HOME/.nvwb/bin/nvwb-cli && \
sudo -E $HOME/.nvwb/bin/nvwb-cli install          # interactive TUI
```

Non-interactive variant (needs passwordless sudo; `--accept` **accepts the EULA**, and
`--drivers` installs GPU drivers and **reboots**):
`sudo $HOME/.nvwb/bin/nvwb-cli install --noninteractive --accept --docker|--podman [--drivers] --uid 1000 --gid 1000`.
Run `nvwb-cli install --help` to confirm the flags for your version. Then add the remote as a
location in the Desktop App (SSH keys: ED25519 recommended, permissions 400/600), or use NVIDIA
Sync or Brev.

**Check:** `~/.nvwb/bin/nvwb-cli version` works on the machine that will run the project, and
`~/.nvwb/bin/nvwb-cli list contexts -o json` lists the location. Install `jq` if it is missing.

## Phase 2: Connect integrations [HUMAN]

- Git host: Desktop App **Settings > Integrations**, or `nvwb-cli connect integration <name>`.
  This is required to publish, to clone private repos, and to set the Git author.
- Optional: the **NGC** integration (private NGC images and models), and **NVIDIA Endpoints**
  (enables the build assistant). These use separate keys.

**Check:** `nvwb-cli list integrations -o json` shows them, and
`nvwb-cli internal get-git-author-config` returns a name and email.

## Phase 3: Create the project from this template

Choose **one** path. Never `git clone` the result outside AI Workbench, or it won't be registered.

### Path A, recommended when the CLI runs on the target location: create, then overlay

AI Workbench writes a correct `spec.yaml` for a current base image, and the template's agent
layer is copied on top:

```bash
~/.nvwb/bin/nvwb-cli list bases -c local -o json | jq -r '.result[].Name'     # pick one
scripts/nvwb/bootstrap.sh create <project-name> --base "Python Basic" \
  --path "$HOME/nvidia-workbench/<project-name>" --no-start      # add --commit to commit the layer
```

### Path B: repo-first (template on GitHub or GitLab, cloned into any location)

1. Make a new repo from this template (GitHub "Use this template", or a copy), and clone it
   *normally to edit only*. This repo isn't an AI Workbench project yet, so a normal clone is fine here.
2. Personalize the spec, confirming the image tag first with `list bases` or NGC:
   ```bash
   scripts/nvwb/init-spec.sh --name <project-name> --description "..." \
     [--image nvidia/ai-workbench/pytorch:<tag> --base-name PyTorch --cuda 12.x] [--gpus 1 --shm 2048]
   scripts/nvwb/lint.sh
   ```
3. Commit, push, and **delete the editing clone**. Then clone into AI Workbench:
   ```bash
   scripts/nvwb/bootstrap.sh clone <repo-url> --path "$HOME/nvidia-workbench/<project-name>" --no-start
   ```
   Or use the Desktop App: **Location > Clone Project**. For a remote location, run on that remote,
   or use the Desktop App.

### Path C: add the agent layer to an existing AI Workbench project

```bash
scripts/nvwb/overlay.sh /abs/path/to/existing/project      # copies only missing files; never edits spec.yaml
```

**Check:** `scripts/nvwb/status.sh` (with `NVWB_PROJECT=<abs path>`) shows the project's name and
build state.

## Phase 4: Configure, build, start

1. **Environment:** add dependencies to `requirements.txt`, `apt.txt`, and the build scripts as
   `docs/nvwb/03-environment.md` describes. Run `scripts/nvwb/lint.sh`.
2. **Secrets [HUMAN]:** declare names in `execution.secrets` (Desktop App, or
   `create secret`/`create environment-variable --is-sensitive`). For values, have the user export
   `NVWB_SECRET_<NAME>` in their shell before running `bootstrap.sh`, or enter them in the Desktop App.
   **Never ask the user to paste a secret into chat.**
3. **Mounts and GPUs** (container stopped): see `docs/nvwb/04-runtime.md`. Host mount sources must
   exist first.
4. **Build and start:**
   ```bash
   NVWB_PROJECT=/abs/path scripts/nvwb/bootstrap.sh up              # build if needed, set secrets, start first app
   ```
5. **Optional agent-in-container:** follow `docs/nvwb/09-agent-sandboxing.md` (opt-in blocks in
   `postBuild.bash` and `variables.env`), then rebuild and restart.

**Check:** `status.sh` shows `build: BUILD_COMPLETE` and the app `RUNNING` with a URL.

## Phase 5: BMAD Method (optional)

Follow `docs/nvwb/bmad/README.md`. In short: install BMAD in the project root
(`npx bmad-method install -m method -t claude-code -y`), run `/bmad setup`, then run
`bmad-project-context` with the **Adopt** intent, and confirm the AI Workbench rules from
`_bmad/custom/rules.toml` load.

## Phase 6: Hand-off

Report to the user:
- the location, project path, base image and CUDA version, and GPU request
- app URLs (temporary: they change on restart)
- anything still on them: unset secrets, host mount sources, integrations, publishing
  (`nvwb-cli publish` or Desktop App **Publish**; needs a clean working tree)
- that every change to environment files needs a rebuild or restart (see `AGENTS.md` section 3)
