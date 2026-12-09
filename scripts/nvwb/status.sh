#!/usr/bin/env bash
# status.sh: report execution mode and AI Workbench project state. Safe: read-only, never prints secret values.
# Usage: scripts/nvwb/status.sh [--json]   (env: NVWB_CTX, NVWB_PROJECT, NVWB_BIN)
set -uo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

MODE="$(nvwb_mode)"
echo "mode: $MODE"

case "$MODE" in
container)
  echo "project: /project (container view)"
  echo "user: $(id -un) (sudo is not available after startup)"
  if command -v nvidia-smi >/dev/null 2>&1 && nvidia-smi >/dev/null 2>&1; then
    echo "gpus:"; nvidia-smi --query-gpu=index,name,memory.total --format=csv,noheader | sed 's/^/  /'
  else
    echo "gpus: none visible"
  fi
  echo "declared secrets (set/unset only):"
  for s in $(nvwb_declared_secrets /project/.project/spec.yaml); do
    if [ -n "${!s+x}" ]; then echo "  $s: set"; else echo "  $s: UNSET"; fi
  done
  echo "note: rebuild/restart/mount changes must be done by the user from the host (Desktop App or CLI)."
  ;;
host)
  command -v jq >/dev/null 2>&1 || nvwb_die "jq is required"
  echo "context: $NVWB_CTX"
  echo "project path: $NVWB_PROJECT"
  if ! S="$(nvwb_status_json 2>/dev/null)"; then
    echo "status: unavailable. Either the context is not running, or this path is not a registered project"
    echo "        (projects must be created/cloned by AI Workbench; see BOOTSTRAP.md)."
    exit 1
  fi
  if [ "${1:-}" = "--json" ]; then printf '%s\n' "$S"; exit 0; fi
  printf '%s' "$S" | jq -r '
    "name: \(.result.Name)",
    "build: \(.result.Environment.BuildState)   run: \(.result.Environment.RunState)",
    "branch: \(.result.CurrentGitBranch.Name // "?")  ahead: \(.result.RepoState.CommitsAhead // 0)  behind: \(.result.RepoState.CommitsBehind // 0)",
    "gpus requested: \(.result.Resources.GPUsRequested // 0)",
    "apps:", (.result.Applications[]? | "  \(.name): \(.info.runState)\(if .info.url then "  \(.info.url)" else "" end)")'
  NAME="$(printf '%s' "$S" | jq -r '.result.Name')"
  echo "logs: ~/.nvwb/logs/workbench.log  ~/.nvwb/logs/nvwb.log"
  for d in "$HOME"/.nvwb/project-runtime-info/"$NAME"-* "$HOME/.nvwb/runtime/$NAME"; do
    [ -d "$d" ] || continue
    echo "runtime folder: $d"
    if [ "$(printf '%s' "$S" | jq -r '.result.Environment.BuildState')" = BUILD_ERROR ] && [ -f "$d/build-output.error" ]; then
      echo "--- last 40 lines of build-output.error ---"; tail -n 40 "$d/build-output.error"
    fi
  done
  echo "declared secrets: $(nvwb_declared_secrets | tr '\n' ' ')"
  ;;
detached)
  echo "AI Workbench is not managing this checkout here (no nvwb-cli, not in a project container)."
  echo "You can edit files and run scripts/nvwb/lint.sh; building requires AI Workbench (see BOOTSTRAP.md)."
  ;;
esac
