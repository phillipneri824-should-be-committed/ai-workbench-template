#!/usr/bin/env bash
# overlay.sh: copy this template's agent + BMAD layer into an EXISTING AI Workbench project.
# Never touches .project/spec.yaml. Never overwrites existing files unless --force.
# Appends missing lines to .gitignore / .gitattributes. Does not commit.
#
# Usage: scripts/nvwb/overlay.sh /abs/path/to/project [--force] [--with-env-files]
#   --with-env-files  also copy preBuild.bash / postBuild.bash / onStart.bash when absent
#                     (AI Workbench usually creates its own; existing ones are always kept)
set -euo pipefail
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
DST="${1:-}"; shift || true
FORCE=false; ENVFILES=false
for a in "$@"; do case "$a" in --force) FORCE=true;; --with-env-files) ENVFILES=true;; *) echo "unknown option $a" >&2; exit 2;; esac; done
[ -n "$DST" ] && [ -d "$DST" ] || { echo "usage: overlay.sh /abs/path/to/project [--force] [--with-env-files]" >&2; exit 2; }
DST="$(cd "$DST" && pwd)"
[ -f "$DST/.project/spec.yaml" ] || { echo "$DST has no .project/spec.yaml: create/clone it with AI Workbench first" >&2; exit 1; }
[ "$SRC" = "$DST" ] && { echo "source and destination are the same" >&2; exit 2; }

copy() {  # copy <relative path>
  local rel="$1"
  if [ -e "$DST/$rel" ] && [ "$FORCE" != true ]; then echo "keep   $rel (exists)"; return; fi
  mkdir -p "$(dirname "$DST/$rel")"; cp -p "$SRC/$rel" "$DST/$rel"; echo "write  $rel"
}
merge_lines() {  # append lines from template file that are missing in destination
  local rel="$1" added=0
  touch "$DST/$rel"
  while IFS= read -r line; do
    [ -z "$line" ] && continue
    grep -qxF -- "$line" "$DST/$rel" || { printf '%s\n' "$line" >> "$DST/$rel"; added=$((added+1)); }
  done < "$SRC/$rel"
  echo "merge  $rel (+$added lines)"
}

cd "$SRC"
for f in AGENTS.md CLAUDE.md BOOTSTRAP.md .mcp.json _bmad/custom/rules.toml; do copy "$f"; done
while IFS= read -r f; do copy "$f"; done < <(find docs/nvwb scripts/nvwb .claude -type f ! -name 'settings.local.json' | sort)
if [ "$ENVFILES" = true ]; then for f in preBuild.bash postBuild.bash onStart.bash; do copy "$f"; done; fi
for d in code models data data/scratch; do mkdir -p "$DST/$d"; done
merge_lines .gitignore
merge_lines .gitattributes
chmod +x "$DST"/scripts/nvwb/*.sh "$DST"/.claude/hooks/*.sh 2>/dev/null || true
echo
echo "done. Review with git diff in $DST, run scripts/nvwb/lint.sh there, then commit"
echo "(nvwb-cli commit -m \"Add agent/BMAD layer\" -c <ctx> -p $DST, or Desktop App > Git)."
