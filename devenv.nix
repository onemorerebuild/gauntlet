{
  git-hooks.hooks.actionlint.args = [
    # actionlint does not know $/ yet
    "-ignore"
    "specifying action \"\\$/[a-z/]+\" in invalid format"
    # Nor the queue of concurrency
    "-ignore"
    "unexpected key \"queue\" for \"concurrency\" section"
  ];
}
