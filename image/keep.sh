# shellcheck shell=bash
# After in-repo: throws away all but what devenv needs to do it again.
set -euo pipefail
export NIX_REMOTE=daemon
cd /env

# The repository itself, and what its tests left behind. The modules of Go are there too, and those stay.
find . -mindepth 1 -maxdepth 1 ! -name .devenv -exec rm -rf {} +
rm -f .devenv/tasks.db*
if [ -d .devenv/test-state ]; then
  find .devenv/test-state -mindepth 1 -maxdepth 1 ! -name go -exec rm -rf {} +
fi

# devenv reads its inputs at every start, but nixpkgs only when something changed. That one is 200 MB in 96,000 files.
roots=/nix/var/nix/gcroots/image
mkdir -p "$roots"
nix path-info --all --size | while read -r path size; do
  if [[ $path == *-source && $size -lt 100000000 ]]; then ln -sfn "$path" "$roots"; fi
done
for path in .devenv/gc/*; do ln -sfn "$(readlink -f "$path")" "$roots"; done
nix-collect-garbage 2>&1 | tail -n 1
