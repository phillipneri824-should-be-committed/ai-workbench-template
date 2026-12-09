#!/usr/bin/env bash
# PostToolUse(Edit|Write) hook: after an AI Workbench environment file changes, remind the agent
# what the change requires (rebuild / restart / compose restart) via additionalContext.
INPUT="$(cat)"
if command -v jq >/dev/null 2>&1; then
  F="$(printf '%s' "$INPUT" | jq -r '.tool_input.file_path // .tool_input.path // empty')"
else
  F="$(printf '%s' "$INPUT" | python3 -c 'import json,sys; t=json.load(sys.stdin).get("tool_input",{}); print(t.get("file_path") or t.get("path") or "")' 2>/dev/null)"
fi
[ -z "$F" ] && exit 0
case "$(basename "$F")" in
  requirements.txt|apt.txt|preBuild.bash|postBuild.bash)
    MSG="AI Workbench: $(basename "$F") changed. This requires a container REBUILD. Build scripts cannot read /project or variables.env; no inline comments in package files. Run scripts/nvwb/lint.sh and tell the user (or, in host mode, rebuild with nvwb-cli build).";;
  spec.yaml)
    MSG="AI Workbench: .project/spec.yaml changed. environment/layout edits need a REBUILD; execution edits (apps, GPUs, mounts, secrets) need a RESTART. Do not leave comments in spec.yaml. Run scripts/nvwb/lint.sh (and nvwb-cli validate project-spec in host mode).";;
  variables.env|onStart.bash)
    MSG="AI Workbench: $(basename "$F") changed. This requires a container RESTART (stop + start), not a rebuild. variables.env must hold no secrets and no hyphenated keys. Run scripts/nvwb/lint.sh.";;
  compose.yaml|compose.yml|docker-compose.yml|docker-compose.yaml)
    MSG="AI Workbench: compose file changed. This requires restarting the compose application (compose CLI needs Docker). Run scripts/nvwb/lint.sh.";;
  *) exit 0;;
esac
printf '{"hookSpecificOutput":{"hookEventName":"PostToolUse","additionalContext":%s}}\n' "$(printf '%s' "$MSG" | python3 -c 'import json,sys;print(json.dumps(sys.stdin.read()))' 2>/dev/null || printf '"%s"' "$MSG")"
exit 0
