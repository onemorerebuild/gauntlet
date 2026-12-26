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
      exec = builtins.readFile ./check-devenv.sh;
    };

    "policy:secrets" = {
      showOutput = true;
      exec = ''
        gitleaks git "$REPO" --log-opts="--full-history HEAD" --redact --no-banner
      '';
    };
  };
}
