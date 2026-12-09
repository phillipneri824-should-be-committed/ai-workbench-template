#!/usr/bin/env bash
# lint.sh: static checks for AI Workbench project files. Needs only bash, grep, sed, awk.
# Encodes rules from NVIDIA's docs (see docs/nvwb/) plus community guidance (marked [community]).
# Usage: scripts/nvwb/lint.sh [project-root]      Exit: 0 = ok/warnings only, 1 = errors.
set -uo pipefail
ROOT="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
cd "$ROOT" || exit 1
ERR=0; WARN=0
TMP="$(mktemp)"; trap 'rm -f "$TMP"' EXIT
err()  { printf 'ERROR  %s\n' "$*"; ERR=$((ERR+1)); }
warn() { printf 'WARN   %s\n' "$*"; WARN=$((WARN+1)); }
# Lines that are not blank and not full-line comments.
content() { [ -f "$1" ] && grep -nvE '^[[:space:]]*(#|$)' "$1" || true; }

SPEC=.project/spec.yaml
# ---- spec.yaml --------------------------------------------------------------------------------
if [ ! -f "$SPEC" ]; then
  err "$SPEC missing: AI Workbench cannot manage this repository without it"
else
  grep -qE '^specVersion:[[:space:]]*v2' "$SPEC" || err "$SPEC: specVersion must be v2"
  grep -qE '^[[:space:]]*#' "$SPEC" && warn "$SPEC: contains comments; AI Workbench rewrites this file and drops them [community]"
  n=$(grep -cE '^[[:space:]]*-?[[:space:]]*type:[[:space:]]*project[[:space:]]*$' "$SPEC")
  [ "$n" -eq 1 ] || err "$SPEC: exactly one 'type: project' mount required (found $n)"
  # Mount targets (only inside the mounts: block)
  awk '/^[[:space:]]*mounts:/{m=1;next} m && /^[^[:space:]-]/{m=0} m && /target:/{sub(/.*target:[[:space:]]*/,""); gsub(/["'\'']/,""); print}' "$SPEC" \
  | while read -r t; do
      case "$t" in
        /project/) ;;
        /project/*) echo "ERROR  $SPEC: mount target '$t' is inside /project/ (not allowed)";;
        /*) case "$t" in */) ;; *) echo "WARN   $SPEC: mount target '$t' should end with '/'";; esac ;;
        *) echo "ERROR  $SPEC: mount target '$t' must be an absolute path";;
      esac
    done > "$TMP" ; while read -r l; do case "$l" in ERROR*) err "${l#ERROR  }";; WARN*) warn "${l#WARN   }";; esac; done < "$TMP"
  g=$(grep -A1 -E '^[[:space:]]*gpu:' "$SPEC" | sed -nE 's/.*requested:[[:space:]]*([0-9]+).*/\1/p' | head -1)
  if [ -n "$g" ] && [ "$g" -gt 8 ]; then err "$SPEC: gpu.requested must be 0-8 (found $g)"; fi
  if [ -n "$g" ] && [ "$g" -gt 1 ] && ! grep -qE 'sharedMemoryMB:[[:space:]]*[1-9]' "$SPEC"; then
    warn "$SPEC: >1 GPU requested; set execution.resources.sharedMemoryMB"
  fi
  if grep -qE 'cuda' "$SPEC" && ! grep -qE 'cuda_version:[[:space:]]*"?[0-9]' "$SPEC"; then
    warn "$SPEC: base looks CUDA-based but cuda_version is not set; driver compatibility checks need it"
  fi
fi
SECRETS="$(grep -E '^[[:space:]]*-?[[:space:]]*variable:' "$SPEC" 2>/dev/null | sed -E 's/.*variable:[[:space:]]*//; s/["'\'' ]//g')"

# ---- package files ----------------------------------------------------------------------------
for f in requirements.txt apt.txt; do
  [ -f "$f" ] || continue
  content "$f" | grep -E '[[:space:]]#' | cut -d: -f1 > "$TMP"
  while read -r ln; do err "$f:$ln: inline comment breaks installs [community]"; done < "$TMP"
done
if [ -f requirements.txt ]; then
  grep -nE -- '--(extra-)?index-url' requirements.txt | while IFS= read -r l; do echo "${l%%:*}"; done > "$TMP"
  while read -r ln; do err "requirements.txt:$ln: --index-url not allowed; install custom-index packages in preBuild.bash [community]"; done < "$TMP"
  unpinned=$(content requirements.txt | sed 's/^[0-9]*://' | grep -vE '(==|~=|===|@|^-|git\+)' | wc -l)
  [ "$unpinned" -gt 0 ] && warn "requirements.txt: $unpinned unpinned package(s); pin versions for reproducible rebuilds"
fi

# ---- build & start scripts ----------------------------------------------------------------------
for f in preBuild.bash postBuild.bash onStart.bash; do
  [ -f "$f" ] || continue
  head -1 "$f" | grep -qE '^#!' || warn "$f: missing shebang"
  [ -x "$f" ] || warn "$f: not executable (chmod +x) [community]"
done
for f in preBuild.bash postBuild.bash; do
  [ -f "$f" ] || continue
  content "$f" | grep -E '/project(/|[[:space:]]|$|")' | while IFS= read -r l; do echo "${l%%:*}"; done > "$TMP"
  while read -r ln; do err "$f:$ln: references /project; build scripts cannot access the project (use onStart.bash or an external source)"; done < "$TMP"
  if [ -f variables.env ]; then
    for k in $(content variables.env | sed 's/^[0-9]*://' | grep -E '^[A-Za-z_][A-Za-z0-9_]*=' | cut -d= -f1); do
      if content "$f" | grep -qE "\\\$\\{?$k\\b"; then err "$f: uses \$$k from variables.env, which is not set at build time"; fi
    done
  fi
done
if [ -f onStart.bash ] && content onStart.bash | grep -qE '(pip3?|conda|apt(-get)?)[[:space:]]+install'; then
  warn "onStart.bash: installs packages at every start; prefer requirements.txt/apt.txt/build scripts"
fi

# ---- variables.env ---------------------------------------------------------------------------
if [ -f variables.env ]; then
  grep -qE '^[[:space:]]*#' variables.env && warn "variables.env: contains comments; AI Workbench manages this file [community]"
  content variables.env | while IFS= read -r l; do
    ln="${l%%:*}"; kv="${l#*:}"; key="${kv%%=*}"
    if ! printf '%s' "$kv" | grep -qE '^[A-Za-z_][A-Za-z0-9_-]*='; then echo "ERROR|variables.env:$ln: not KEY=VALUE"; continue; fi
    case "$key" in *-*) echo "ERROR|variables.env:$ln: '$key' contains a hyphen (not allowed)";; esac
    if printf '%s' "$key" | grep -qiE '(TOKEN|SECRET|PASSWORD|PASSWD|CREDENTIAL|API_?KEY)' && [ -n "${kv#*=}" ]; then
      echo "ERROR|variables.env:$ln: '$key' looks sensitive; declare it as a secret (execution.secrets), not in variables.env"
    fi
    for s in $SECRETS; do [ "$key" = "$s" ] && echo "ERROR|variables.env:$ln: '$key' is declared as a secret in spec.yaml; its value must not be in the repo"; done
  done > "$TMP"
  while IFS='|' read -r lvl msg; do [ "$lvl" = ERROR ] && err "$msg"; done < "$TMP"
fi

# ---- compose ----------------------------------------------------------------------------------
found=()
for f in compose.yaml compose.yml docker-compose.yml docker-compose.yaml deploy/compose.yaml deploy/compose.yml deploy/docker-compose.yml deploy/docker-compose.yaml; do
  [ -f "$f" ] && found+=("$f")
done
[ "${#found[@]}" -gt 1 ] && warn "multiple compose files (${found[*]}); AI Workbench uses the first in its search order"
for f in "${found[@]}"; do
  if grep -qE 'device_ids|count:' "$f" && grep -qE 'requested:[[:space:]]*[1-9]' "$SPEC" 2>/dev/null; then
    warn "$f: compose services request GPUs while the project container also requests GPUs; check they fit"
  fi
done

# ---- git hygiene ------------------------------------------------------------------------------
if [ -f .gitattributes ]; then
  for d in data models; do grep -qE "^$d/\*\* .*filter=lfs" .gitattributes || warn ".gitattributes: $d/** is not LFS-tracked"; done
fi
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  git ls-files | grep -E '(^|/)(secrets\.env|\.env)$' | while read -r f; do echo "$f"; done > "$TMP"
  while read -r f; do err "$f is tracked by git; secrets must never be committed"; done < "$TMP"
  git ls-files -z | xargs -0 -r du -k 2>/dev/null | awk '$1 > 51200 {print $2}' | grep -vE '^(data|models)/' > "$TMP" || true
  while read -r f; do warn "$f is >50 MB and outside data/ or models/ (not LFS); use LFS or a mount"; done < "$TMP"
fi

echo "---"
echo "lint: $ERR error(s), $WARN warning(s)"
[ "$ERR" -eq 0 ]
