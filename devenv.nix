{
  git-hooks.hooks.actionlint.args = [
    # An action in the repository of the workflow itself. actionlint does not know this form yet.
    "-ignore"
    "specifying action \"\\$/[a-z]+\" in invalid format"
  ];
}
