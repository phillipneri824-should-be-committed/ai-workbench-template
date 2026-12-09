#!/usr/bin/env bash
# shellcheck shell=bash
# lib.sh: helpers for driving NVIDIA AI Workbench from scripts and agents.
#
# Follows NVIDIA's documented convention for scripts/agents:
#   https://docs.nvidia.com/ai-workbench/how-to/cli/cli-scripting
#   - call the binary (~/.nvwb/bin/nvwb-cli), never the interactive `nvwb` shell wrapper
#   - pass -c <context> and -p <absolute project path> explicitly; never activate/open
#   - use -o json for anything parsed; errors are {"error","detail"} with exit code 1
#
# Usage:  source scripts/nvwb/lib.sh
# Env:    NVWB_BIN (default ~/.nvwb/bin/nvwb-cli), NVWB_CTX (default local),
#         NVWB_PROJECT (default: the repository containing this script)

NVWB_BIN="${NVWB_BIN:-$HOME/.nvwb/bin/nvwb-cli}"
NVWB_CTX="${NVWB_CTX:-local}"
NVWB_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NVWB_TEMPLATE_ROOT="$(cd "$NVWB_LIB_DIR/../.." && pwd)"
NVWB_PROJECT="${NVWB_PROJECT:-$NVWB_TEMPLATE_ROOT}"

nvwb_log()  { printf '[nvwb] %s\n' "$*" >&2; }
nvwb_die()  { printf '[nvwb] ERROR: %s\n' "$*" >&2; exit 1; }

# Execution mode: container | host | detached  (see AGENTS.md section 1)
nvwb_mode() {
  if [ -f /project/.project/spec.yaml ]; then echo container
  elif [ -x "$NVWB_BIN" ]; then echo host
  else echo detached
  fi
}

# Run the CLI binary. On failure, print the structured error to stderr and return non-zero.
nvwb() {
  local out rc
  out="$("$NVWB_BIN" "$@")"; rc=$?
  if [ $rc -ne 0 ]; then
    if command -v jq >/dev/null 2>&1 && printf '%s' "$out" | jq -e '.error' >/dev/null 2>&1; then
      printf '[nvwb] %s failed: %s (%s)\n' "$1" \
        "$(printf '%s' "$out" | jq -r '.error')" "$(printf '%s' "$out" | jq -r '.detail // ""')" >&2
    else
      printf '[nvwb] %s failed (exit %s): %s\n' "$1" "$rc" "$out" >&2
    fi
    return $rc
  fi
  [ -n "$out" ] && printf '%s\n' "$out"
  return 0
}

nvwb_require_ready() {
  [ "$(nvwb_mode)" = container ] && nvwb_die "inside the project container: nvwb-cli is not available here. Ask the user to run this on the host."
  [ -x "$NVWB_BIN" ] || nvwb_die "nvwb-cli not found at $NVWB_BIN. The full local install (or a remote install) is required; see BOOTSTRAP.md."
  command -v jq >/dev/null 2>&1 || nvwb_die "jq is required (e.g. sudo apt-get install -y jq / brew install jq)."
  if [ "${NVWB_AUTOSTART_CONTEXT:-false}" = true ]; then
    nvwb internal ensure-context-ready "$NVWB_CTX" >/dev/null || nvwb_die "could not start context '$NVWB_CTX'"
  fi
  nvwb list projects -c "$NVWB_CTX" -o json >/dev/null \
    || nvwb_die "context '$NVWB_CTX' is not reachable/running. Start it (Desktop App, or NVWB_AUTOSTART_CONTEXT=true) and retry."
}

nvwb_status_json() { nvwb status -c "$NVWB_CTX" -p "$NVWB_PROJECT" -o json; }
nvwb_build_state() { nvwb_status_json | jq -r '.result.Environment.BuildState // "UNKNOWN"'; }
nvwb_run_state()   { nvwb_status_json | jq -r '.result.Environment.RunState // "UNKNOWN"'; }
nvwb_first_app()   { nvwb_status_json | jq -r '.result.Applications[0].name // empty'; }
nvwb_is_registered() {
  nvwb list projects -c "$NVWB_CTX" -o json 2>/dev/null \
    | jq -e --arg p "$NVWB_PROJECT" '[.result[]? | .. | strings] | index($p)' >/dev/null 2>&1
}

# Poll until the build leaves BUILDING. Returns 0 on BUILD_COMPLETE.
nvwb_wait_for_build() {
  local timeout="${1:-3600}" waited=0 state
  while :; do
    state="$(nvwb_build_state)"
    case "$state" in
      BUILD_COMPLETE) nvwb_log "build complete"; return 0 ;;
      BUILD_ERROR)    nvwb_log "build FAILED; see scripts/nvwb/status.sh and docs/nvwb/10-troubleshooting.md"; return 1 ;;
      BUILDING|NO_BUILD) ;;
      *) nvwb_log "unexpected build state '$state'"; return 1 ;;
    esac
    [ "$waited" -ge "$timeout" ] && { nvwb_log "timed out waiting for build"; return 1; }
    sleep 10; waited=$((waited + 10))
  done
}

# Secret names declared in spec.yaml execution.secrets (names only; values are never read).
nvwb_declared_secrets() {
  local spec="${1:-$NVWB_PROJECT/.project/spec.yaml}"
  [ -f "$spec" ] || return 0
  grep -E '^[[:space:]]*-?[[:space:]]*variable:[[:space:]]*' "$spec" \
    | sed -E 's/^[[:space:]]*-?[[:space:]]*variable:[[:space:]]*//; s/["'\'' ]//g'
}

# Set secrets from NVWB_SECRET_<NAME> environment variables (value piped via stdin, never argv).
# Requires the container to be STOPPED or CONTAINER_NOT_CREATED.
nvwb_set_secrets_from_env() {
  local name var
  for name in $(nvwb_declared_secrets); do
    var="NVWB_SECRET_${name}"
    if [ -n "${!var:-}" ]; then
      if printf '%s' "${!var}" | nvwb create environment-variable "$name" - --is-sensitive \
           -c "$NVWB_CTX" -p "$NVWB_PROJECT" -o json >/dev/null 2>&1 \
        || printf '%s' "${!var}" | nvwb update environment-variable "$name" - \
           -c "$NVWB_CTX" -p "$NVWB_PROJECT" -o json >/dev/null; then
        nvwb_log "secret $name configured from \$$var"
      else
        nvwb_log "could not set secret $name (container must be stopped)"
      fi
    else
      nvwb_log "secret $name not provided (set \$$var, or configure it in the Desktop App)"
    fi
  done
}
