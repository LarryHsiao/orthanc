import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:xterm/xterm.dart';

import 'pane_bar.dart';
import 'status_fit.dart';
import 'status_text.dart';
import 'window_status.dart';

/// The strip along the bottom of a window, for what is the same in every
/// pane: the servers running on this machine, what is left of each account's
/// quota, and the weather. A quote takes whatever room they leave.
///
/// It keeps its height with nothing to show, so the terminals above never
/// reflow on its account. What gives way in a narrow window is [statusFit]'s
/// to say.
class StatusBar extends StatelessWidget {
  const StatusBar({
    super.key,
    required this.status,
    required this.theme,
    required this.onOpen,
    this.showsQuote = true,
  });

  static const height = PaneBar.height;
  static const moreKey = Key('status-more-servers');

  static const _padding = 8.0;
  static const _widestServer = 180.0;
  static const _widestAccount = 80.0;
  static const _partGap = 5.0;

  final ValueListenable<WindowStatus> status;
  final TerminalTheme theme;

  /// Opens a server the user clicked.
  final void Function(Uri uri) onOpen;

  /// Whether the user wants the quote drawn at all.
  final bool showsQuote;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: _padding),
      decoration: BoxDecoration(
        color: theme.background,
        border: Border(top: BorderSide(color: _faded(0.2))),
      ),
      child: ValueListenableBuilder(
        valueListenable: status,
        builder: (context, status, _) => LayoutBuilder(
          builder: (context, constraints) =>
              _row(context, status, constraints.maxWidth),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, WindowStatus status, double width) {
    final style = DefaultTextStyle.of(
      context,
    ).style.copyWith(fontSize: 11, color: theme.foreground);
    double measure(String text) => _measure(context, text, style);
    final now = clock.now();
    final more = measure('+${status.servers.length}');
    final fit = _fit(status, now, width: width, more: more, measure: measure);
    final quotaRoom = width - more - statusGroupGap;
    return DefaultTextStyle(
      style: style,
      maxLines: 1,
      child: Row(
        children: [
          Expanded(child: _leading(status, fit)),
          const SizedBox(width: statusGroupGap),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: math.max(0, quotaRoom)),
            // A number cut short reads as another number, so they shrink.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: _quotas(status.quotas, now, showsGauges: fit.showsGauges),
            ),
          ),
          if (fit.showsWeather) ...[
            const SizedBox(width: statusGroupGap),
            _weather(status.weather),
          ],
        ],
      ),
    );
  }

  StatusFit _fit(
    WindowStatus status,
    DateTime now, {
    required double width,
    required double more,
    required double Function(String text) measure,
  }) => statusFit(
    width: width,
    servers: _serverWidths(status.servers, measure),
    quotas: _quotasWidth(status.quotas, now, measure),
    gauges: _gaugesWidth(status.quotas),
    weather: measure(status.weather ?? _noWeather),
    more: more,
  );

  /// The servers, and after them the quote where there is room for one.
  Widget _leading(WindowStatus status, StatusFit fit) {
    final servers = _servers(status.servers, fit.shownServers);
    final quote = status.quote;
    if (quote == null || !showsQuote || !fit.showsQuote) return servers;
    return Row(
      spacing: statusGroupGap,
      children: [
        servers,
        Expanded(child: _quote(quote)),
      ],
    );
  }

  // Quote

  Widget _quote(String quote) => Center(
    child: Tooltip(
      message: quote,
      child: Text(
        quote,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: _dim),
      ),
    ),
  );

  // Servers

  static const _noServers = 'No servers running';

  List<double> _serverWidths(
    List<LocalServer> servers,
    double Function(String text) measure,
  ) => servers.isEmpty
      ? [measure(_noServers)]
      : [
          for (final server in servers)
            math.min(_widestServer, measure(server.label)),
        ];

  Widget _servers(List<LocalServer> servers, int shown) {
    if (servers.isEmpty) return shown == 0 ? const SizedBox() : _none;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: statusServerGap,
      children: [
        for (final server in servers.take(shown))
          // Alone it may have less room than its name wants.
          if (shown == 1) Flexible(child: _server(server)) else _server(server),
        if (shown < servers.length) _more(servers, servers.length - shown),
      ],
    );
  }

  Widget get _none => Text(
    _noServers,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(color: _dim),
  );

  Widget _server(LocalServer server) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: _widestServer),
    child: Tooltip(
      message: '${server.label}\n${server.uri}',
      child: _button(
        onTapUp: (_) => onOpen(server.uri),
        child: Text(server.label, overflow: TextOverflow.ellipsis),
      ),
    ),
  );

  Widget _more(List<LocalServer> servers, int hidden) => Builder(
    builder: (context) => _button(
      key: moreKey,
      onTapUp: (details) => _openMenu(context, servers, details.globalPosition),
      child: Text('+$hidden', style: TextStyle(color: _dim)),
    ),
  );

  /// Never a focusable button: a click here must leave the keyboard with the
  /// terminal.
  Widget _button({
    Key? key,
    required GestureTapUpCallback onTapUp,
    required Widget child,
  }) => Semantics(
    button: true,
    child: MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTapUp: onTapUp,
        child: child,
      ),
    ),
  );

  Future<void> _openMenu(
    BuildContext context,
    List<LocalServer> servers,
    Offset at,
  ) async {
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final chosen = await showMenu<Uri>(
      context: context,
      position: RelativeRect.fromRect(
        at & Size.zero,
        Offset.zero & overlay.size,
      ),
      items: [
        for (final server in servers)
          PopupMenuItem(value: server.uri, child: Text(server.label)),
      ],
    );
    if (chosen != null) onOpen(chosen);
  }

  // Quotas

  static const _noQuota = 'No quota data';

  Widget _quotas(
    List<AccountQuota> quotas,
    DateTime now, {
    required bool showsGauges,
  }) {
    if (quotas.isEmpty) return Text(_noQuota, style: TextStyle(color: _dim));
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: statusGroupGap,
      children: [
        for (final quota in quotas)
          Tooltip(
            message: quotaDetail(quota, now),
            child: _quota(quota, now, showsGauges: showsGauges),
          ),
      ],
    );
  }

  Widget _quota(AccountQuota quota, DateTime now, {required bool showsGauges}) {
    final isStale = quota.isStale(now);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: _partGap,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _widestAccount),
          child: Text(quota.label, overflow: TextOverflow.ellipsis),
        ),
        for (final (name, window) in quota.windows) ...[
          Text(
            name,
            style: TextStyle(color: _ink(window, isStale: isStale)),
          ),
          if (showsGauges)
            StatusGauge(
              share: window.remainingPercent / 100,
              color: _ink(window, isStale: isStale),
              track: _faded(0.2),
            ),
          Text(
            remainingText(window),
            style: TextStyle(color: _ink(window, isStale: isStale)),
          ),
        ],
        if (isStale)
          Text(agoText(quota.updatedAt, now), style: TextStyle(color: _dim)),
      ],
    );
  }

  double _quotasWidth(
    List<AccountQuota> quotas,
    DateTime now,
    double Function(String text) measure,
  ) {
    if (quotas.isEmpty) return measure(_noQuota);
    return statusGroupGap * (quotas.length - 1) +
        quotas.fold(
          0.0,
          (sum, quota) => sum + _quotaWidth(quota, now, measure),
        );
  }

  double _quotaWidth(
    AccountQuota quota,
    DateTime now,
    double Function(String text) measure,
  ) {
    final texts = [
      for (final (name, window) in quota.windows) ...[
        name,
        remainingText(window),
      ],
      if (quota.isStale(now)) agoText(quota.updatedAt, now),
    ];
    return texts.fold(
      math.min(_widestAccount, measure(quota.label)),
      (sum, text) => sum + _partGap + measure(text),
    );
  }

  double _gaugesWidth(List<AccountQuota> quotas) =>
      quotas.expand((quota) => quota.windows).length *
      (StatusGauge.width + _partGap);

  // Weather

  static const _noWeather = 'No weather data';

  Widget _weather(String? weather) => weather == null
      ? Text(_noWeather, style: TextStyle(color: _dim))
      : Text(weather);

  // Colours and measures

  /// At these shares of a quota left, its colour turns from the last.
  static const _plenty = 50;
  static const _some = 30;

  Color _ink(QuotaWindow window, {required bool isStale}) {
    if (isStale) return _dim;
    if (window.remainingPercent >= _plenty) return theme.green;
    if (window.remainingPercent >= _some) return theme.yellow;
    return theme.red;
  }

  Color get _dim => _faded(0.7);

  /// The palette's ink, let into its background.
  Color _faded(double strength) =>
      Color.lerp(theme.background, theme.foreground, strength)!;

  static double _measure(BuildContext context, String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width.ceilToDouble();
    painter.dispose();
    return width;
  }
}

/// A short bar, filled as far as [share] of it.
class StatusGauge extends StatelessWidget {
  const StatusGauge({
    super.key,
    required this.share,
    required this.color,
    required this.track,
  });

  static const width = 36.0;
  static const _height = 5.0;

  final double share;
  final Color color;
  final Color track;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(_height / 2),
    child: Container(
      width: width,
      height: _height,
      color: track,
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: share,
        child: Container(color: color),
      ),
    ),
  );
}
