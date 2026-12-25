{
  git-hooks.hooks.actionlint.args = [
    # actionlint does not know $/ yet
    "-ignore"
    "specifying action \"\\$/[a-z]+\" in invalid format"
  ];
}
