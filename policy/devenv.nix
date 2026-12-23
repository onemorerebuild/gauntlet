# What every repository has to meet. Each task is a check of its own in verify.yml.
# REPO is the repository to look at: its own devenv has no say in this.
{ pkgs, ... }:
{
  imports = [ ./triage.nix ];

  cachix.enable = false;

  packages = [
    pkgs.git
    pkgs.gitleaks
    pkgs.yq-go
  ];

  tasks = {
    "policy:devenv".exec = ''
      cd "$REPO"
      fail() { echo "$1"; exit 1; }
      [ -f devenv.yaml ] || fail "there is no devenv.yaml"
      git ls-files --error-unmatch devenv.lock >/dev/null 2>&1 || fail "devenv.lock is not committed"
      yq -e '.imports[] | select(. == "loadout/base" or . == "./base")' devenv.yaml >/dev/null 2>&1 ||
        fail "devenv.yaml does not import loadout/base"
    '';

    "policy:secrets".exec = ''
      gitleaks git "$REPO" --log-opts="--full-history HEAD" --redact --no-banner
    '';
  };
}
