{
  tasks."build:flake" = {
    showOutput = true;
    exec = ''
      set -euo pipefail
      cd "$REPO"

      # upload:cache sends everything that is linked in this directory
      mkdir -p .devenv/state/build
      # A flake does not have to have packages
      nix eval --json --impure --expr \
        "builtins.attrNames ((builtins.getFlake \"git+file://$REPO\").packages.\''${builtins.currentSystem} or { })" |
        jq -r '.[] | ".#" + .' |
        xargs --no-run-if-empty nix build --out-link .devenv/state/build/package --print-build-logs

      nix flake check --print-build-logs
    '';
  };
}
