#!/usr/bin/env bash
# Gets the first of $NAMES that exists, and says how to run it: DOCKER_ARGS has what every run needs.
set -euo pipefail
channel=${CHANNEL:?}
# shellcheck source=image/keys.sh
source "$(dirname "$0")/keys.sh"

docker login ghcr.io --username "$GITHUB_ACTOR" --password-stdin <<<"$TOKEN" >/dev/null 2>&1 || true

# Is another run making an image of this branch at this moment?
making() {
  local run
  gh api "repos/$GITHUB_REPOSITORY/actions/runs?branch=$channel&status=in_progress&per_page=20" --jq '.workflow_runs[].id' |
    while read -r run; do
      gh api "repos/$GITHUB_REPOSITORY/actions/runs/$run/jobs?per_page=50" \
        --jq '.jobs[] | select((.name | endswith("Make the image")) and .status != "completed") | .id'
    done | grep -q .
}

image=
for name in ${NAMES,,}; do
  # A new one that is almost there is better than an old one.
  if [ "$name" = "$repository" ] && ! fits "$name"; then
    for _ in {1..60}; do
      making || break
      [ "${waited:-}" ] || echo "Waits for the new image of $channel."
      waited=yes
      sleep 10
    done
  fi
  if error=$(docker pull --quiet "$registry/$name:$channel" 2>&1 >/dev/null); then
    image=$registry/$name:$channel
    break
  fi
  echo "$name:$channel: ${error##*: }"
done
if [ -z "$image" ]; then
  echo "No image, so this goes on without."
  exit
fi

# Only for what changed since the image was made. As a mount, so an image never has the password.
caches=$RUNNER_TEMP/image
mkdir -p "$caches"
"$here/caches.sh" "$caches"

echo "In $image"
echo "image=$image" >>"$GITHUB_OUTPUT"
# devenv keeps its evaluation per name of the machine. Some tests are only strict when CI is set.
args="--rm --privileged --hostname devenv --env CI --env GITHUB_ACTIONS --volume $GITHUB_WORKSPACE:/repo:ro"
args+=" --volume $caches/caches.conf:/etc/nix/caches.conf:ro --volume $caches/netrc:/etc/nix/netrc:ro"
echo "DOCKER_ARGS=$args" >>"$GITHUB_ENV"
