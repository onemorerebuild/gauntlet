# REPO is the repository to check
{ pkgs, ... }:
{
  imports = [
    ./build.nix
    ./upload.nix
  ];

  cachix.enable = false;

  packages = [
    pkgs.git
    pkgs.gitleaks
    pkgs.jq
  ];

  tasks = {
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
