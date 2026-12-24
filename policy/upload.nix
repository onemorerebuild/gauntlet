{ pkgs, ... }:
{
  packages = [ pkgs.niks3 ];

  # Only after the tests. A build task links its results in the state of devenv: they may come from another
  # cache, and then they were not built here.
  tasks."upload:cache".exec = ''
    set -euo pipefail
    shopt -s nullglob
    cd "$REPO"

    # Another machine can be sending the same file, and the one that is last gets an error.
    push() {
      niks3 push --auth-token-script "$NIKS3_AUTH_TOKEN_SCRIPT" "$@" || {
        sleep 15
        niks3 push --auth-token-script "$NIKS3_AUTH_TOKEN_SCRIPT" "$@"
      }
    }

    # Nix reads the source of an input before it knows what to fetch.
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

    # The name leads to the package without reading any source.
    push --pin "devenv-$(jq -r .nodes.devenv.locked.rev devenv.lock)" \
      "$(nix path-info "$(readlink -f "$(type -P devenv)")")"
  '';
}
