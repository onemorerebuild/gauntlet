# What every repository has to meet. Each task of policy is a check of its own in verify.yml.
# REPO is the repository to look at: its own devenv has no say in this.
{ pkgs, ... }:
{
  imports = [ ./upload.nix ];

  cachix.enable = false;

  packages = [
    pkgs.git
    pkgs.gitleaks
    pkgs.jq
  ];

  tasks = {
    # Tests come from the devenv of the repository, so without the base there would be nothing to fail.
    "policy:devenv" = {
      showOutput = true;
      exec = ''
        cd "$REPO"
        failed=0
        ask() {
          local what=$1 why=$2
          shift 2
          if "$@" >/dev/null 2>&1; then echo "✓ $what"; else echo "✖ $what: $why"; failed=1; fi
        }
        # Asks the devenv itself, because the base can come in by way of a profile.
        base() {
          local hook=git-hooks.hooks.gitleaks.enable
          env -u DEVENV_ROOT devenv --no-tui eval "$hook" | jq -e --arg hook "$hook" '.[$hook] == true'
        }
        ask "devenv.yaml" "there is none" test -f devenv.yaml
        ask "devenv.lock" "it is not committed" git ls-files --error-unmatch devenv.lock
        ask "base of loadout" "gitleaks is not on" base
        exit "$failed"
      '';
    };

    "policy:secrets" = {
      showOutput = true;
      exec = ''
        gitleaks git "$REPO" --log-opts="--full-history HEAD" --redact --no-banner
      '';
    };
  };
}
