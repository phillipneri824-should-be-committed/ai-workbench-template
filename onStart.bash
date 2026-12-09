#!/bin/bash
# onStart.bash: runs at EVERY container start (AI Workbench release 2026.06.5+), after the base
# image entrypoint, as the project user with TEMPORARY passwordless sudo (removed when this exits).
#
#   - /project/ IS mounted here (unlike the build scripts).
#   - Must finish quickly and must not run a foreground service; background anything long-lived.
#   - Must be idempotent: it runs on every start.
#   - Do not install packages here (slow, non-reproducible). Use the build files instead.
# Editing this file requires a RESTART (stop + start), not a rebuild.
# Docs: https://docs.nvidia.com/ai-workbench/how-to/environments/onstart-script
set -euo pipefail

# --- Optional: install container-scoped Claude Code settings (opt-in) ------------------------
# Copies .claude/container/settings.json to ~/.claude/settings.json unless the user has
# replaced it with their own. See docs/nvwb/09-agent-sandboxing.md.
NVWB_INSTALL_CLAUDE_SETTINGS="${NVWB_INSTALL_CLAUDE_SETTINGS:-false}"
if [ "$NVWB_INSTALL_CLAUDE_SETTINGS" = "true" ] && [ -f /project/.claude/container/settings.json ]; then
  mkdir -p "$HOME/.claude"
  src=/project/.claude/container/settings.json
  dst="$HOME/.claude/settings.json"
  stamp="$HOME/.claude/.nvwb-managed.sha256"
  new_sha=$(sha256sum "$src" | cut -d' ' -f1)
  if [ ! -f "$dst" ] || { [ -f "$stamp" ] && [ "$(sha256sum "$dst" | cut -d' ' -f1)" = "$(cat "$stamp")" ]; }; then
    cp "$src" "$dst"
    echo "$new_sha" > "$stamp"
    echo "onStart: installed container Claude Code settings"
  else
    echo "onStart: ~/.claude/settings.json was customized; leaving it alone"
  fi
fi
