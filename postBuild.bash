#!/bin/bash
# postBuild.bash: runs during the container BUILD, after apt.txt / requirements.txt are installed.
#
# Same build-context rules as preBuild.bash: no /project/, no variables.env, network is OK.
# Use it for IDE servers, extensions, tools from source, and preparing mount targets.
# Editing this file requires a REBUILD.
# Docs: https://docs.nvidia.com/ai-workbench/how-to/environments/postbuild-script
set -e

# --- Mount targets -----------------------------------------------------------------------
# NVIDIA recommends creating host/volume mount targets at build time to avoid permission issues.
# Adjust the user if your base image does not use `workbench`.
# sudo mkdir -p /mnt/datasets /cache && sudo chown workbench:workbench /mnt/datasets /cache

# --- Optional: Claude Code inside the project container (opt-in) -----------------------------
# From https://docs.nvidia.com/ai-workbench/quickstart/quickstart-claude-install
# bubblewrap = process sandbox (reduced mode in containers), socat = network proxying, jq = hooks.
# sudo apt-get update && sudo apt-get install -y jq bubblewrap socat
# curl -fsSL https://claude.ai/install.sh | bash

# --- Optional: BMAD Method prerequisites in the container (opt-in) --------------------------
# BMAD v7 needs Node.js 22+, npm, git and uv. Only needed if agents run BMAD *inside* the container.
# curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash - && sudo apt-get install -y nodejs
# curl -LsSf https://astral.sh/uv/install.sh | sh

# --- Keep the image lean ------------------------------------------------------------------
sudo apt-get clean
sudo rm -rf /var/lib/apt/lists/*
