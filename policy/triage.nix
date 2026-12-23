# What a pull request gets. PR is its address, REPO the repository, BASE and HEAD the commits.
{ pkgs, ... }:
{
  packages = [
    pkgs.gh
    pkgs.jq
  ];

  tasks = {
    "triage:labels".exec = ''
      cd "$REPO"
      label() {
        gh label create "$1" --color "$2" --force >/dev/null
        gh pr edit "$PR" --add-label "$1" >/dev/null
        echo "$1"
      }
      type=$(gh pr view "$PR" --json title --jq '.title | capture("^(?<type>[a-z]+)(\\([^)]*\\))?!?: ").type? // empty')
      [ -z "$type" ] || label "$type" 0e8a16
      git diff --name-only "$BASE...$HEAD" | sed -n 's|^parts/\([^/]*\)/.*|\1|p' | sort -u |
        while read -r part; do label "part: $part" 1d76db; done
    '';

    "triage:comment" = {
      exec = ''
        cd "$REPO"
        version() { git show "$1:parts/$2/pin.json" 2>/dev/null | jq -r .version; }
        {
          echo "| Part | Was | Becomes |"
          echo "| --- | --- | --- |"
          git diff --name-only "$BASE...$HEAD" | sed -n 's|^parts/\([^/]*\)/.*|\1|p' | sort -u |
            while read -r part; do
              echo "| $part | $(version "$BASE" "$part") | $(version "$HEAD" "$part") |"
            done
        } >"$DEVENV_STATE/comment"
        if [ "$(wc -l <"$DEVENV_STATE/comment")" = 2 ]; then
          echo "No part changes." >"$DEVENV_STATE/comment"
        fi
        gh pr comment "$PR" --edit-last --create-if-none --body-file "$DEVENV_STATE/comment"
      '';
      after = [ "triage:labels" ];
    };
  };
}
