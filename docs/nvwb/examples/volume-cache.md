# Recipe: persistent model and package caches on a volume mount

Goal: keep multi-GB downloads (Hugging Face, torch hub, pip) off Git and across container restarts.
Volume data survives stops and rebuilds **on that host only**.

1. **Create the mount target at build time** to avoid permission issues. Add to `postBuild.bash`, then rebuild:
   ```bash
   sudo mkdir -p /cache && sudo chown workbench:workbench /cache
   ```
2. **Add a volume mount** with the container stopped (host mode):
   ```bash
   ~/.nvwb/bin/nvwb-cli create mount --help   # confirm flags for your version first
   ```
   Or use **Project Tab > Project Container > Mounts > Add > Volume Mount**, target `/cache/`.
   The result in `spec.yaml` looks like this:
   ```yaml
   - type: volume
     target: /cache/
     description: Model and package caches
     options: volumeName=<project-name>-cache
   ```
3. **Point tools at it** in `variables.env` (no comments in that file), then restart:
   ```
   HF_HOME=/cache/huggingface
   TORCH_HOME=/cache/torch
   PIP_CACHE_DIR=/cache/pip
   ```
4. In container mode you can't do steps 1 to 3 yourself. Edit the files and ask the user to rebuild,
   add the mount, and restart.

Caveat: `nvwb-cli delete mount` on a volume **deletes its data**.
