import 'dart:math' as math;

/// The space between one group in the status bar and the next.
const statusGroupGap = 14.0;

/// The space between one server and the next.
const statusServerGap = 12.0;

/// The least a server's name is cut down to before it moves to the menu.
const _narrowestServer = 60.0;

/// The least room a quote is drawn in.
const _narrowestQuote = 120.0;

/// What of the status bar there is room for.
class StatusFit {
  const StatusFit({
    required this.showsWeather,
    required this.showsGauges,
    required this.shownServers,
    this.showsQuote = false,
  });

  final bool showsWeather;
  final bool showsGauges;
  final bool showsQuote;

  /// How many servers are named in the bar; the rest are in its menu.
  final int shownServers;
}

/// Fits the bar into [width], giving up first the quote, then the weather, then
/// the gauges beside the quotas, then the servers from the last one on. The
/// quotas' numbers always stay.
///
/// [quotas] is their width without [gauges], and [more] is that of the
/// button that opens the menu.
StatusFit statusFit({
  required double width,
  required List<double> servers,
  required double quotas,
  required double gauges,
  required double weather,
  required double more,
}) {
  final spare = width - quotas - statusGroupGap;
  final named = _rowWidth(servers);
  final whole = named + gauges + statusGroupGap + weather;
  if (whole <= spare) {
    return StatusFit(
      showsQuote: spare - whole - statusGroupGap >= _narrowestQuote,
      showsWeather: true,
      showsGauges: true,
      shownServers: servers.length,
    );
  }
  return StatusFit(
    showsWeather: false,
    showsGauges: named + gauges <= spare,
    shownServers: _shownServers(servers, spare: spare, more: more),
  );
}

double _rowWidth(List<double> servers) =>
    servers.fold(0.0, (sum, width) => sum + width) +
    statusServerGap * math.max(0, servers.length - 1);

int _shownServers(
  List<double> servers, {
  required double spare,
  required double more,
}) {
  if (_rowWidth(servers) <= spare) return servers.length;
  final besideMore = spare - statusServerGap - more;
  for (var count = servers.length - 1; count > 0; count--) {
    if (_rowWidth(servers.sublist(0, count)) <= besideMore) return count;
  }
  // One name may be cut short rather than leave the bar with none.
  final room = servers.length == 1 ? spare : besideMore;
  return room >= _narrowestServer ? 1 : 0;
}
