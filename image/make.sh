#!/usr/bin/env bash
# Makes the image of a repository: make.sh <from> <repository> <to> <key>
# It runs devenv test once in the image <from>, and keeps what devenv fetched for that.
#
#   bare    devenv and Nix, from default.nix
#   stock   from bare, with the repository in stock: only the base of loadout
#   others  from stock, so each adds only what is its own
set -euo pipefail
from=$1 repository=$(readlink -f "$2") to=$3 key=$4
name=make-$$
podman=${PODMAN:-podman}
trap '$podman rm --force "$name" >/dev/null' EXIT

# The stock has no lock of its own: it takes what loadout is now.
run='[ -e devenv.lock ] || { devenv --no-tui update && git add devenv.lock; }
  check-devenv && devenv --no-tui test'

# devenv keeps its evaluation per name of the machine, so that has to be the same in every run. MAKE_ARGS is for what
# this machine adds, such as its caches. A mount does not end up in the image.
# shellcheck disable=SC2016,SC2086
$podman run --name "$name" --hostname devenv --privileged ${MAKE_ARGS:-} \
  --volume "$repository:/repo:ro" "$from" bash -c 'in-repo bash -c "$1" && keep' make "$run"
$podman commit --quiet \
  --change 'CMD ["in-repo", "devenv", "--no-tui", "test"]' \
  --change "LABEL key=$key" \
  --change "LABEL org.opencontainers.image.source=https://github.com/${GITHUB_REPOSITORY:-}" \
  "$name" "$to" >/dev/null
