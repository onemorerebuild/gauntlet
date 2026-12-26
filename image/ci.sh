#!/usr/bin/env bash
# The images of a repository in the registry. ci.sh <channel> says which are to be made, and ci.sh <channel> <image>...
# makes those.
set -euo pipefail
channel=$1
shift
# shellcheck source=image/keys.sh
source "$(dirname "$0")/keys.sh"

# Does the token of this run give packages: write?
may_write() {
  local url=https://ghcr.io/v2/${registry#*/}/$repository/blobs/uploads/ token
  token=$(curl -fsS --config - "https://ghcr.io/token?scope=repository:${registry#*/}/$repository:pull,push" \
    <<<"user = \"$GITHUB_ACTOR:${TOKEN:?}\"" | jq -r .token) || return 1
  [ "$(curl -sS -o /dev/null -w '%{http_code}' -X POST -H "Authorization: Bearer $token" "$url")" = 202 ]
}

if [ $# = 0 ]; then
  if ! may_write; then
    echo "This repository does not give packages: write, so it has no image."
    exit
  fi
  # The image of a repository starts with the stock.
  if [ "$repository" != gauntlet ] && ! skopeo inspect "docker://$registry/stock:$channel" >/dev/null 2>&1; then
    echo "This repository may not read the stock of $channel, so it has no image."
    exit
  fi
  # These two are of everyone, and only gauntlet may write them.
  images=("$repository")
  if [ "$repository" = gauntlet ]; then images=(bare stock gauntlet); fi
  make=()
  for image in "${images[@]}"; do
    fits "$image" || make+=("$image")
  done
  echo "To make: ${make[*]:-nothing}"
  echo "make=${make[*]}" >>"$GITHUB_OUTPUT"
  exit
fi
wanted=" $* "
wanted() { [[ $wanted == *" $1 "* ]]; }

export PODMAN="sudo podman"
step() { printf '%4ds  %s\n' "$SECONDS" "$1"; }

# Layers that are there already are not sent again.
send() {
  sudo podman push --quiet --compression-format zstd --compression-level 6 "$1"
  step "sent $1"
}

caches=$RUNNER_TEMP/make
mkdir -p "$caches"
"$here/caches.sh" "$caches"
# The cache of GitHub is nearer. Its hook is of this machine, so that stays out.
if [ -n "${HESTIA_BIN:-}" ]; then
  grep -hE '^extra-(substituters|trusted-public-keys)' "$(dirname "$HESTIA_BIN")/nix.conf" >>"$caches/caches.conf" || true
fi
export MAKE_ARGS="--network host --volume $caches/caches.conf:/etc/nix/caches.conf:ro --volume $caches/netrc:/etc/nix/netrc:ro"

make() {
  echo "::group::Log of $3"
  "$here/make.sh" "$@"
  echo "::endgroup::"
  step "made $3"
  send "$3"
}

if wanted bare; then
  nixpkgs=$(nix flake prefetch --json "github:cachix/devenv-nixpkgs/$(rev nixpkgs)" | jq -r .storePath)
  devenv=$(readlink -f "$(command -v devenv)" | cut -d/ -f1-4)
  stream=$(nix build --impure --no-link --print-out-paths --file "$here" \
    --argstr nixpkgs "$nixpkgs" --argstr devenv "$devenv" 2>/dev/null)
  "$stream" 2>/dev/null | sudo podman load --quiet
  sudo podman build --quiet --tag "$registry/bare:$channel" --label "key=$(key bare)" \
    --label "org.opencontainers.image.source=https://github.com/$GITHUB_REPOSITORY" - <<<"FROM localhost/bare:latest"
  step "made bare"
  send "$registry/bare:$channel"
fi

if wanted stock; then
  # Before loadout is fetched: when it changes in between, the image is made once more instead of never.
  stock=$(key stock)
  only=$(mktemp -d)
  cp "$here"/stock/* "$only"
  sed -i "s#/loadout/dev#/loadout/$channel#" "$only/devenv.yaml"
  grep -q "/loadout/$channel$" "$only/devenv.yaml"
  git -C "$only" init --quiet
  git -C "$only" add --all
  make "$registry/bare:$channel" "$only" "$registry/stock:$channel" "$stock"
fi

if wanted "$repository"; then
  make "$registry/stock:$channel" "$GITHUB_WORKSPACE" "$registry/$repository:$channel" "$(key "$repository")"
fi
