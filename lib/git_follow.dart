/// Which session's worktree the Git pane shows while none is pinned.
enum GitFollow {
  /// The terminal last focused.
  focus('Following'),

  /// An agent at work, wherever the focus is.
  work('Working');

  const GitFollow(this.label);

  final String label;

  GitFollow get other => switch (this) {
    GitFollow.focus => GitFollow.work,
    GitFollow.work => GitFollow.focus,
  };
}

/// The session to show: the one at work when following work, and the focused
/// one otherwise or until any has worked.
String? followedSession(
  GitFollow follow, {
  required String? focused,
  required String? worked,
}) => switch (follow) {
  GitFollow.focus => focused,
  GitFollow.work => worked ?? focused,
};

/// The session to count as at work, given those [working] now in the order
/// they started. [current] keeps its place for as long as it works, so
/// several at once do not trade the pane back and forth; once all have
/// stopped, the last one stays.
String? workedSession(String? current, List<String> working) =>
    working.contains(current) ? current : working.lastOrNull ?? current;
