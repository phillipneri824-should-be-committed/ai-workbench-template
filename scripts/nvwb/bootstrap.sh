#!/usr/bin/env bash
# bootstrap.sh: host-side setup of an AI Workbench project, following NVIDIA's documented agent flow
# (clone/create -> check state -> build -> set secrets -> start app).
# Source: https://docs.nvidia.com/ai-workbench/how-to/cli/cli-agents
#
# Usage:
#   bootstrap.sh clone  <git-url>     --path /abs/project/dir [opts]   # repo already has .project/spec.yaml
#   bootstrap.sh create <name>        --path /abs/project/dir --base "Python Basic" [opts]
#   bootstrap.sh up                   [--path /abs/project/dir] [opts] # existing registered project
# Options:
#   --ctx <context>    AI Workbench location (default: local)
#   --app <name>       app to start (default: first app); --no-start to skip starting
#   --no-build         skip the build step
#   --commit           (create only) commit the overlaid agent layer via `nvwb-cli commit`
# Secrets: for every name in spec.yaml execution.secrets, the value is taken from the environment
#   variable NVWB_SECRET_<NAME> if set (piped via stdin; never placed on the command line).
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

CMD="${1:-}"; shift || true
ARG=""; case "$CMD" in clone|create) ARG="${1:-}"; shift || true;; up) ;; *) sed -n '2,19p' "$0"; exit 2;; esac
BASE=""; APP=""; START=true; BUILD=true; COMMIT=false
while [ $# -gt 0 ]; do
  case "$1" in
    --path) NVWB_PROJECT="$2"; shift 2;;   --ctx) NVWB_CTX="$2"; shift 2;;
    --base) BASE="$2"; shift 2;;           --app) APP="$2"; shift 2;;
    --no-start) START=false; shift;;       --no-build) BUILD=false; shift;;
    --commit) COMMIT=true; shift;;
    *) nvwb_die "unknown option: $1";;
  esac
done
case "$NVWB_PROJECT" in /*) ;; *) nvwb_die "--path must be an absolute path (the CLI identifies projects by path)";; esac
export NVWB_PROJECT NVWB_CTX NVWB_BIN

nvwb_require_ready

case "$CMD" in
clone)
  [ -n "$ARG" ] || nvwb_die "clone needs a git URL"
  [ -e "$NVWB_PROJECT" ] && nvwb_die "$NVWB_PROJECT already exists"
  nvwb_log "cloning $ARG -> $NVWB_PROJECT (context $NVWB_CTX)"
  nvwb clone project "$ARG" --projectPath "$NVWB_PROJECT" -c "$NVWB_CTX" -o json >/dev/null
  ;;
create)
  [ -n "$ARG" ] || nvwb_die "create needs a project name"
  [ -n "$BASE" ] || nvwb_die "create needs --base \"<base environment name>\"; list them with: $NVWB_BIN list bases -c $NVWB_CTX -o json | jq -r '.result[].Name'"
  [ -e "$NVWB_PROJECT" ] && nvwb_die "$NVWB_PROJECT already exists"
  BASE_ID="$(nvwb list bases -c "$NVWB_CTX" -o json | jq -r --arg n "$BASE" '.result[] | select(.Name == $n) | .Id' | head -1)"
  [ -n "$BASE_ID" ] || nvwb_die "no base environment named '$BASE'"
  nvwb_log "creating $ARG from base '$BASE' ($BASE_ID) at $NVWB_PROJECT"
  nvwb create project "$ARG" --base-environment-id "$BASE_ID" --projectPath "$NVWB_PROJECT" -c "$NVWB_CTX" -o json >/dev/null
  "$NVWB_LIB_DIR/overlay.sh" "$NVWB_PROJECT" --with-env-files
  if [ "$COMMIT" = true ]; then
    nvwb commit -m "Add agent and BMAD layer from nvwb-bmad-template" -c "$NVWB_CTX" -p "$NVWB_PROJECT" >/dev/null
    nvwb_log "committed agent layer"
  else
    nvwb_log "agent layer copied but NOT committed (use --commit, or commit after review)"
  fi
  ;;
up)
  nvwb_is_registered || nvwb_log "warning: $NVWB_PROJECT not found in 'list projects'; it must be created/cloned by AI Workbench"
  ;;
esac

S="$(nvwb_status_json)" || nvwb_die "cannot read project status for $NVWB_PROJECT"
nvwb_log "project '$(printf '%s' "$S" | jq -r '.result.Name')': build=$(printf '%s' "$S" | jq -r '.result.Environment.BuildState') run=$(printf '%s' "$S" | jq -r '.result.Environment.RunState')"

# Secrets can only be changed while the container is stopped / not created.
case "$(nvwb_run_state)" in
  RUNNING) nvwb_log "container is running; skipping secret configuration (stop it to change secrets)";;
  *) nvwb_set_secrets_from_env;;
esac

if [ "$BUILD" = true ]; then
  case "$(nvwb_build_state)" in
    BUILD_COMPLETE) nvwb_log "already built (use '$NVWB_BIN build --full-build -c $NVWB_CTX -p $NVWB_PROJECT' to force)";;
    BUILDING) nvwb_wait_for_build;;
    *) nvwb_log "building (this can take a while for large base images)"
       nvwb build -c "$NVWB_CTX" -p "$NVWB_PROJECT" >/dev/null || true
       nvwb_wait_for_build || nvwb_die "build failed: run scripts/nvwb/status.sh; see docs/nvwb/10-troubleshooting.md";;
  esac
fi

if [ "$START" = true ]; then
  [ -n "$APP" ] || APP="$(nvwb_first_app)"
  if [ -z "$APP" ]; then
    nvwb_log "no applications defined; starting the container only"
    nvwb start --container -c "$NVWB_CTX" -p "$NVWB_PROJECT" >/dev/null
  else
    nvwb_log "starting app '$APP'"
    nvwb start "$APP" -c "$NVWB_CTX" -p "$NVWB_PROJECT" --no-browser >/dev/null \
      || nvwb_die "start failed: unset secrets block start; configure them (NVWB_SECRET_<NAME>) or in the Desktop App"
  fi
fi
"$NVWB_LIB_DIR/status.sh" || true
