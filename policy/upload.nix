{ pkgs, ... }:
{
  packages = [ pkgs.niks3 ];

  tasks."upload:cache".exec = ''
    set -euo pipefail
    shopt -s nullglob
    cd "$REPO"

    # The tests may have run in an image, and then this machine has no shell yet
    [ -e .devenv/profile ] || env -u DEVENV_ROOT devenv --no-tui shell -- true

    # Fails when another machine sends the same file
    push() {
      niks3 push --auth-token-script "$NIKS3_AUTH_TOKEN_SCRIPT" "$@" || {
        sleep 15
        niks3 push --auth-token-script "$NIKS3_AUTH_TOKEN_SCRIPT" "$@"
      }
    }

    # Nix needs these before it can fetch anything
    sources=$(
      jq -r '.nodes[].locked | select(.type == "github") | "github:\(.owner)/\(.repo)/\(.rev)"' devenv.lock |
        while read -r source; do
          nix flake prefetch --json "$source" | jq -r .storePath
        done
    )
    built=$(
      nix path-info --all --json --json-format 1 |
        jq -r 'to_entries[] | select(.value.ultimate and .value.deriver) | .key'
    )
    mapfile -t paths < <(nix path-info .devenv/profile $sources $built .devenv/state/build/* | sort -u)
    push "''${paths[@]}"

    push --pin "devenv-$(jq -r .nodes.devenv.locked.rev devenv.lock)" \
      "$(nix path-info "$(readlink -f "$(type -P devenv)")")"
  '';
}
