#!/usr/bin/env bash
# Prints what is not in the cache yet: parts, each for a runner of its own, and repos.
set -euo pipefail

parts='[]'
repos='[]'
for repo in $(jq -r 'keys[]' repos.json); do
  entry=$(jq -c --arg repo "$repo" '.[$repo]' repos.json)
  flake="github:$OWNER/$repo/dev"
  input=$(jq -r '.input // empty' <<<"$entry")
  if [ -n "$input" ]; then
    lock=$(curl -fsSL "https://raw.githubusercontent.com/$OWNER/$repo/dev/devenv.lock")
    flake=$(jq -r --arg input "$input" '.nodes[.nodes.root.inputs[$input]].locked | "github:\(.owner)/\(.repo)/\(.rev)"' <<<"$lock")
  fi
  package="$flake#$(jq -r .package <<<"$entry")"
  path=$(nix eval --raw "$package.outPath")
  hash=$(basename "$path" | cut -c1-32)
  status=$(curl -sS -o /dev/null -w '%{http_code}' --user "nix:$TOKEN" "${CACHE%/}/$hash.narinfo")
  case $status in
    200)
      echo "$repo: $package is in the cache" >&2
      continue
      ;;
    404) ;;
    *)
      echo "The cache answers $status" >&2
      exit 1
      ;;
  esac
  echo "$repo: building $package" >&2
  parts=$(jq -c --arg repo "$repo" --arg package "$package" --argjson entry "$entry" \
    '. + [$entry.parts // [] | .[] | {repo: $repo, package: $package, names: .}]' <<<"$parts")
  repos=$(jq -c --arg repo "$repo" '. + [$repo]' <<<"$repos")
done
echo "parts=$parts"
echo "repos=$repos"
