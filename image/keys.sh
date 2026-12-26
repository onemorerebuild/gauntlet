# shellcheck shell=bash
# For $channel. Every image has a key of what it was made from. Is that the same as now, then there is nothing to do.
here=$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")
policy=$here/../policy
channel=${channel:?}
registry=ghcr.io/${GITHUB_REPOSITORY_OWNER,,}
repository=${GITHUB_REPOSITORY#*/}
repository=${repository,,}

hash() { sha256sum | cut -c1-16; }
rev() { jq -r ".nodes.\"$1\".locked.rev" "$policy/devenv.lock"; }

# What the image $1 has to be made from now.
key() {
  case $1 in
    bare)
      { cat "$here"/{default.nix,in-repo.sh,keep.sh} "$policy/check-devenv.sh" && rev devenv && rev nixpkgs; } | hash
      ;;
    stock)
      {
        key bare
        git ls-remote "https://github.com/$GITHUB_REPOSITORY_OWNER/loadout" "refs/heads/$channel" | cut -f1
        cat "$here"/stock/*
      } | hash
      ;;
    *)
      { key bare && git -C "$GITHUB_WORKSPACE" ls-files --stage -- 'devenv.*' '*.nix' .scripts .tack; } | hash
      ;;
  esac
}

# Is the image $1 in the registry made from that?
fits() {
  [ "$(skopeo inspect --format '{{ index .Labels "key" }}' "docker://$registry/$1:$channel" 2>/dev/null)" = "$(key "$1")" ]
}
