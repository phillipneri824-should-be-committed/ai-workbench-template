#!/bin/bash
# preBuild.bash: runs during the container BUILD, before apt.txt / requirements.txt are installed.
#
# Runs as the container user with passwordless sudo, inside an isolated build context:
#   - /project/ is NOT available. Never cp, cd, or pip install from project files here.
#   - variables.env is NOT loaded. Define any variable you need inside this script.
#   - Network sources (apt repos, PyPI, GitHub, URLs) ARE available.
# Changes are baked into the image. Editing this file requires a REBUILD.
# Docs: https://docs.nvidia.com/ai-workbench/how-to/environments/prebuild-script
set -e

# Example: add an apt repository or signing key before apt.txt is processed.
# sudo add-apt-repository -y ppa:example/repo && sudo apt-get update

# Example: packages that need a custom index (e.g. CUDA-specific PyTorch wheels) belong here,
# NOT in requirements.txt (which must not contain --index-url / --extra-index-url).
# pip install --no-cache-dir torch==2.5.1 --index-url https://download.pytorch.org/whl/cu124
