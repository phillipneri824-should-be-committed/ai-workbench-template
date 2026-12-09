#!/usr/bin/env bash
# init-spec.sh: personalize .project/spec.yaml of a fresh copy of this template (repo-first path).
# Use BEFORE the repo is cloned into AI Workbench. For an already-managed project, use the
# Desktop App / CLI instead (they keep AI Workbench state consistent).
#
# Usage:
#   scripts/nvwb/init-spec.sh --name my-project [--description "..."] [--gpus N] [--shm MB]
#       [--registry nvcr.io] [--image nvidia/ai-workbench/python-basic:1.0.8]
#       [--base-name "Python Basic"] [--base-description "..."] [--cuda 12.2] [--distro-release 22.04]
#
# Image tags change: confirm the current ones with `nvwb-cli list bases -c local -o json` or NGC.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SPEC="$ROOT/.project/spec.yaml"
NAME=""; DESC=""; GPUS=""; SHM=""; REG=""; IMG=""; BNAME=""; BDESC=""; CUDA=""; REL=""
while [ $# -gt 0 ]; do
  case "$1" in
    --name) NAME="$2"; shift 2;;            --description) DESC="$2"; shift 2;;
    --gpus) GPUS="$2"; shift 2;;            --shm) SHM="$2"; shift 2;;
    --registry) REG="$2"; shift 2;;         --image) IMG="$2"; shift 2;;
    --base-name) BNAME="$2"; shift 2;;      --base-description) BDESC="$2"; shift 2;;
    --cuda) CUDA="$2"; shift 2;;            --distro-release) REL="$2"; shift 2;;
    -h|--help) sed -n '2,12p' "$0"; exit 0;;
    *) echo "unknown option: $1" >&2; exit 2;;
  esac
done
[ -n "$NAME" ] || { echo "--name is required" >&2; exit 2; }
printf '%s' "$NAME" | grep -qE '^[a-z0-9][a-z0-9_-]*$' || { echo "--name: lowercase letters, digits, '-' and '_' only" >&2; exit 2; }
[ -z "$GPUS" ] || { [ "$GPUS" -ge 0 ] && [ "$GPUS" -le 8 ]; } || { echo "--gpus must be 0-8" >&2; exit 2; }
command -v python3 >/dev/null || { echo "python3 is required" >&2; exit 1; }

NAME="$NAME" DESC="$DESC" GPUS="$GPUS" SHM="$SHM" REG="$REG" IMG="$IMG" BNAME="$BNAME" BDESC="$BDESC" \
CUDA="$CUDA" REL="$REL" NOW="$(date -u +%Y-%m-%dT%H:%M:%SZ)" python3 - "$SPEC" <<'PY'
import os, re, sys
path = sys.argv[1]; s = open(path).read(); e = os.environ
def sub(pattern, value, text, count=1):
    new, n = re.subn(pattern, lambda m: m.group(1) + value, text, count=count, flags=re.M)
    if n == 0: sys.exit(f"init-spec: could not find {pattern!r} in spec.yaml (was it already customized?)")
    return new
q = lambda v: '"' + v.replace('"', '\\"') + '"'
s = sub(r'^(  name: ).*$', e["NAME"], s)
s = sub(r'^(  image: ).*$', "project-" + e["NAME"], s)
s = sub(r'^(  createdOn: ).*$', q(e["NOW"]), s)
if e["DESC"]:  s = sub(r'^(  description: ).*$', e["DESC"], s)
if e["REG"]:   s = sub(r'^(    registry: ).*$', e["REG"], s)
if e["IMG"]:   s = sub(r'^(    image: ).*$', e["IMG"], s)
if e["BNAME"]: s = sub(r'^(    name: ).*$', e["BNAME"], s)
if e["BDESC"]: s = sub(r'^(    description: ).*$', e["BDESC"], s)
if e["REL"]:   s = sub(r'^(    os_distro_release: ).*$', q(e["REL"]), s)
if e["GPUS"]:  s = sub(r'^(      requested: ).*$', e["GPUS"], s)
if e["SHM"]:   s = sub(r'^(    sharedMemoryMB: ).*$', e["SHM"], s)
if e["CUDA"]:
    if re.search(r'^    cuda_version: ', s, re.M): s = sub(r'^(    cuda_version: ).*$', q(e["CUDA"]), s)
    else: s = sub(r'^(    schema_version: v2)$', "\n    cuda_version: " + q(e["CUDA"]), s)
open(path, "w").write(s)
PY
echo "updated $SPEC:"
grep -E '^  (name|image|description|createdOn):|^    (registry|image|name|cuda_version|os_distro_release):|requested:|sharedMemoryMB:' "$SPEC"
echo "next: commit, push to GitHub/GitLab, then clone with AI Workbench (see BOOTSTRAP.md)."
