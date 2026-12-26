# shellcheck shell=bash
# Runs a command in a copy of /repo, so nothing here changes the repository itself: in-repo devenv test
set -euo pipefail

if [ ! -d /repo/.git ]; then
  echo "Mount a repository on /repo. A worktree does not work, because its .git is somewhere else."
  exit 1
fi

# What is on GitHub, and what is not committed yet.
cd /repo
cp -r .git /env
git ls-files -z --cached --others --exclude-standard | while IFS= read -rd "" file; do
  if [ -e "$file" ] || [ -L "$file" ]; then printf '%s\0' "$file"; fi
done | xargs -0r cp -rP --preserve=mode,timestamps --parents -t /env
cd /env
find . -mindepth 1 -maxdepth 1 ! -name .devenv -exec chown -hR devenv:devenv {} +

# devenv crashes when it has to build without the daemon.
nix-daemon >/tmp/nix-daemon.log 2>&1 &
until [ -S /nix/var/nix/daemon-socket/socket ]; do
  if ! kill -0 $! 2>/dev/null; then
    cat /tmp/nix-daemon.log
    exit 1
  fi
  sleep 0.05
done

# Some things refuse to run as root, such as PostgreSQL.
exec chroot --userspec=devenv --skip-chdir / \
  env HOME=/home/devenv USER=devenv NIX_REMOTE=daemon REPO=/env "$@"
