#!/usr/bin/env bash
# Runs devenv test. The log runs along in a closed group, and below that is what came out of it.
set -uo pipefail

# verify.yml uploads, after this. loadout v0.1.0 still has an upload of its own, that looks at this.
unset NIKS3_SERVER_URL

log=$(mktemp)
echo "::group::Log of devenv test"
devenv --no-tui test 2>&1 | tee "$log"
status=${PIPESTATUS[0]}
echo "::endgroup::"
sed -i 's/\x1b\[[0-9;]*m//g' "$log"

hooks=$(sed '/^#/d' .pre-commit-config.yaml 2>/dev/null |
  jq -r '[.repos[].hooks[] | select(.stages | index("pre-commit") or index("pre-push")) | .id] | unique | join(", ")')
# Steps that only wait for others have no command.
steps=$(sed -nE 's/^(✓|✖) Running ([a-z0-9-]+:[^ ]+) in ([^ ]+)( \(failed\))?$/\1 \2 \3/p' "$log")

# shellcheck disable=SC1091
where="on $(. /etc/os-release && echo "$ID $VERSION_ID") (${RUNNER_ENVIRONMENT:-local})"
with="devenv $(devenv --version | cut -d' ' -f2)"
loadout=$(jq -r '.nodes.loadout // empty | "loadout \(.original.ref // "") (\(.locked.rev[0:7]))"' devenv.lock)
where="$where, $with${loadout:+, $loadout}"

if [ "$status" = 0 ]; then
  echo "All good, $where"
else
  echo "Failed, $where"
  grep -E '\.(Failed)$' "$log" | sort -u | sed -E 's/\.+Failed$//; s/^ */  ✖ /'
  echo
  # What the failed steps said, without the progress of Nix.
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
