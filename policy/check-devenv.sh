# shellcheck shell=bash
# Does the devenv of the repository in $REPO have what every repository needs? Runs on a machine with devenv, and in the
# image of a repository.
cd "$REPO" || exit 1
failed=0

ask() {
  local what=$1 why=$2
  shift 2
  if "$@" >/dev/null 2>&1; then
    echo "✓ $what"
  else
    echo "✖ $what: $why"
    failed=1
  fi
}

# shellcheck disable=SC2329
base() {
  [[ $(env -u DEVENV_ROOT devenv --no-tui eval git-hooks.hooks.gitleaks.enable) == *'"git-hooks.hooks.gitleaks.enable": true'* ]]
}

ask "devenv.yaml" "there is none" test -f devenv.yaml
ask "devenv.lock" "it is not committed" git ls-files --error-unmatch devenv.lock
ask "base of loadout" "gitleaks is not on" base
exit "$failed"
