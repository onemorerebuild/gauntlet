#!/usr/bin/env bash
set -uo pipefail

# loadout v0.1.0 uploads too when this is set
unset NIKS3_SERVER_URL

# On this machine, or in $IMAGE
config=.pre-commit-config.yaml
if [ -n "${IMAGE:-}" ]; then
  out=$(mktemp -d)
  chmod 777 "$out"
  config=$out/config
  run() {
    # shellcheck disable=SC2016,SC2086
    docker run $DOCKER_ARGS --volume "$out:/out" "$IMAGE" in-repo bash -c \
      'devenv --no-tui test; status=$?; cp .pre-commit-config.yaml /out/config; exit $status'
  }
  # shellcheck disable=SC2086
  version=$(docker run $DOCKER_ARGS "$IMAGE" devenv --version)
  image="in ${IMAGE##*/}, "
else
  run() { devenv --no-tui test; }
  version=$(devenv --version)
  image=
fi

log=$(mktemp)
echo "::group::Log of devenv test"
run 2>&1 | tee "$log"
status=${PIPESTATUS[0]}
echo "::endgroup::"
sed -i 's/\x1b\[[0-9;]*m//g' "$log"

hooks=$(sed '/^#/d' "$config" 2>/dev/null |
  jq -r '[.repos[].hooks[] | select(.stages | index("pre-commit") or index("pre-push")) | .id] | unique | join(", ")')
steps=$(sed -nE 's/^(✓|✖) Running ([a-z0-9-]+:[^ ]+) in ([^ ]+)( \(failed\))?$/\1 \2 \3/p' "$log")

# shellcheck disable=SC1091
where="on $(. /etc/os-release && echo "$ID $VERSION_ID") (${RUNNER_ENVIRONMENT:-local})"
with="${image}devenv $(cut -d' ' -f2 <<<"$version")"
loadout=$(jq -r '.nodes.loadout // empty | "loadout \(.original.ref // "") (\(.locked.rev[0:7]))"' devenv.lock)
where="$where, $with${loadout:+, $loadout}"

if [ "$status" = 0 ]; then
  echo "All good, $where"
else
  echo "Failed, $where"
  grep -E '\.(Failed)$' "$log" | sort -u | sed -E 's/\.+Failed$//; s/^ */  ✖ /'
  echo
  grep -vE '^(• |✓ |copying path|unpacking|building |  /nix/store/|this (path|derivation)|these |warning: ignoring the client|  evaluating file|✖ )|\.(Passed|Skipped)$|\)Skipped$|^ *$' "$log" | tail -n 60
fi
echo
printf '%s\n' "$steps" | while read -r mark name time; do printf '%s %-32s %s\n' "$mark" "$name" "$time"; done
echo
echo "Hooks: $hooks"

if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  {
    echo "Ran $where"
    echo
    echo "| | Step | Time |"
    echo "| --- | --- | --- |"
    printf '%s\n' "$steps" | while read -r mark name time; do echo "| $mark | $name | $time |"; done
    echo
    echo "**Hooks:** $hooks"
    grep -E '\.Failed$' "$log" | sort -u | sed -E 's/\.+Failed$//; s/^ */- ✖ /'
  } >>"$GITHUB_STEP_SUMMARY"
fi
exit "$status"
