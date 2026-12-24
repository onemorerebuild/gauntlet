{
  tasks."build:flake" = {
    showOutput = true;
    exec = ''
      set -euo pipefail
      cd "$REPO"

      # upload:cache sends everything that is linked in this directory
      mkdir -p .devenv/state/build
      system=$(nix eval --impure --raw --expr builtins.currentSystem)
      nix eval --json ".#packages.$system" --apply builtins.attrNames |
        jq -r '.[] | ".#" + .' |
        xargs nix build --out-link .devenv/state/build/package --print-build-logs

      nix flake check --print-build-logs
    '';
  };
}
