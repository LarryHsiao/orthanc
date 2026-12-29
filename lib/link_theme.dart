/// The pictures the Link pane can show, in the order its menu lists them:
/// the two easiest to read first, then the ornamental ones.
enum LinkTheme {
  heartbeat('Heartbeat'),
  sequencer('Sequencer'),
  neuralLink('Neural Link'),
  city('City at Night'),
  nightSky('Night Sky'),
  village('Village'),
  warpDrive('Warp Drive'),
  powerGrid('Power Grid'),
  nightTrain('Night Train'),
  nightRoad('Night Road'),
  cat('Cat');

  const LinkTheme(this.label);

  /// What the menu and the pane's bar call it.
  final String label;

  /// The theme after this one, coming round to the first after the last.
  LinkTheme get next => values[(index + 1) % values.length];

  /// The theme before this one, coming round to the last before the first.
  LinkTheme get previous => values[(index - 1 + values.length) % values.length];
}
