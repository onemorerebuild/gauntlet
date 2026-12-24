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
    # Asks the devenv itself, because the base can come in by way of a profile.
    "policy:devenv".exec = ''
      cd "$REPO"
      fail() { echo "$1"; exit 1; }
      [ -f devenv.yaml ] || fail "there is no devenv.yaml"
      git ls-files --error-unmatch devenv.lock >/dev/null 2>&1 || fail "devenv.lock is not committed"
      hook=git-hooks.hooks.gitleaks.enable
      env -u DEVENV_ROOT devenv --no-tui eval "$hook" | jq -e --arg hook "$hook" '.[$hook] == true' >/dev/null ||
        fail "the devenv does not have the base of loadout"
    '';

    "policy:secrets".exec = ''
      gitleaks git "$REPO" --log-opts="--full-history HEAD" --redact --no-banner
    '';
  };
}
