#!/usr/bin/env bash
# Writes how Nix gets at our own cache, for in an image: caches.sh <directory>. Needs $CACHE and $CACHE_TOKEN.
set -euo pipefail
directory=$1
: >"$directory/caches.conf"
: >"$directory/netrc"
chmod 600 "$directory/netrc"
[ -n "${CACHE:-}" ] || exit 0

config=$(curl -fsS "${CACHE%/}/api/cache-config") || exit 0
{
  jq -r '"extra-substituters = \(.substituter_url)?priority=35"' <<<"$config"
  jq -r '"extra-trusted-public-keys = \(.public_keys | join(" "))"' <<<"$config"
} >"$directory/caches.conf"
host=${CACHE#https://}
printf 'machine %s\nlogin nix\npassword %s\n' "${host%%/*}" "${CACHE_TOKEN:-}" >"$directory/netrc"
