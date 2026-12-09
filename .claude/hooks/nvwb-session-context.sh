#!/usr/bin/env bash
# SessionStart hook: tell the agent which AI Workbench mode it is in. Stdout is added to context.
# Never prints secret values.
ROOT="${CLAUDE_PROJECT_DIR:-$(pwd)}"
NVWB_BIN="${NVWB_BIN:-$HOME/.nvwb/bin/nvwb-cli}"
if [ -f /project/.project/spec.yaml ]; then
  echo "AI Workbench: CONTAINER mode (inside the project container; repo at /project)."
  echo "- No sudo, no nvwb CLI, cannot rebuild/restart/add mounts: edit files and tell the user what to run."
  echo "- Changes to requirements.txt/apt.txt/preBuild.bash/postBuild.bash/spec.yaml environment need a REBUILD;"
  echo "  variables.env/onStart.bash/spec.yaml execution need a RESTART; compose.yaml needs a COMPOSE RESTART."
  if command -v nvidia-smi >/dev/null 2>&1 && nvidia-smi >/dev/null 2>&1; then
    echo "- GPUs visible: $(nvidia-smi --query-gpu=name --format=csv,noheader | paste -sd, -)"
  else
    echo "- No GPUs visible in this container."
  fi
elif [ -x "$NVWB_BIN" ]; then
  echo "AI Workbench: HOST mode (nvwb-cli at $NVWB_BIN). Call the binary with -c/-p/-o json; see docs/nvwb/07-cli-for-agents.md."
  if command -v jq >/dev/null 2>&1; then
    S="$("$NVWB_BIN" status -c "${NVWB_CTX:-local}" -p "$ROOT" -o json 2>/dev/null)"
    if printf '%s' "$S" | jq -e '.result' >/dev/null 2>&1; then
      printf '%s' "$S" | jq -r '"- project \(.result.Name): build=\(.result.Environment.BuildState) run=\(.result.Environment.RunState) branch=\(.result.CurrentGitBranch.Name // "?")"'
    else
      echo "- This path is not a registered project on context '${NVWB_CTX:-local}' (or the context is stopped). See BOOTSTRAP.md."
    fi
  fi
else
  echo "AI Workbench: DETACHED mode (no nvwb-cli, not in a project container). Edit + scripts/nvwb/lint.sh only; see BOOTSTRAP.md to set up."
fi
echo "Rules: AGENTS.md. Reference: docs/nvwb/. Never print or log secret variables declared in .project/spec.yaml."
exit 0
