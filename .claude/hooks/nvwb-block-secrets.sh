#!/usr/bin/env bash
# PreToolUse(Bash) hook, adapted from NVIDIA's example in
# https://docs.nvidia.com/ai-workbench/quickstart/quickstart-claude-sandbox
# Blocks Bash commands that reference secret variable names declared in spec.yaml, dump the
# environment, or read AI Workbench secret stores. Exit 2 = block (stderr is shown to the agent).
INPUT="$(cat)"
if command -v jq >/dev/null 2>&1; then
  COMMAND="$(printf '%s' "$INPUT" | jq -r '.tool_input.command // empty')"
else
  COMMAND="$(printf '%s' "$INPUT" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("tool_input",{}).get("command",""))' 2>/dev/null)"
fi
[ -z "$COMMAND" ] && exit 0
ROOT="${CLAUDE_PROJECT_DIR:-$(pwd)}"
SPEC=""
for s in /project/.project/spec.yaml "$ROOT/.project/spec.yaml"; do [ -f "$s" ] && { SPEC="$s"; break; }; done

# Always block reading AI Workbench's per-host secret store.
if printf '%s' "$COMMAND" | grep -qE 'secrets\.env|project-runtime-info'; then
  echo "Blocked: AI Workbench secret values (secrets.env / project-runtime-info) must not be read by agents." >&2
  exit 2
fi
[ -z "$SPEC" ] && exit 0
SECRETS="$(grep -E '^[[:space:]]*-?[[:space:]]*variable:' "$SPEC" | sed -E 's/.*variable:[[:space:]]*//; s/["'\'' ]//g')"
[ -z "$SECRETS" ] && exit 0

# Block whole-environment dumps when secrets exist.
if printf '%s' "$COMMAND" | grep -qE '(^|[;&|[:space:]])(env|printenv|set|declare[[:space:]]+-p|export[[:space:]]+-p|compgen[[:space:]]+-v)([[:space:]]*($|[;&|>]))'; then
  echo "Blocked: command dumps environment variables while secrets are configured." >&2
  exit 2
fi
if printf '%s' "$COMMAND" | grep -qE '/proc/[^[:space:]]*/environ'; then
  echo "Blocked: reading /proc/*/environ exposes secrets." >&2
  exit 2
fi
while IFS= read -r secret; do
  [ -z "$secret" ] && continue
  if printf '%s' "$COMMAND" | grep -qF "$secret"; then
    echo "Blocked: command references secret variable '$secret'. Code may read it at runtime; agents must not print or handle it in shell commands." >&2
    exit 2
  fi
done <<< "$SECRETS"
exit 0
