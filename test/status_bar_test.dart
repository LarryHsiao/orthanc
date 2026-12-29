import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/settings.dart';
import 'package:orthanc/status_bar.dart';
import 'package:orthanc/terminal_color_schemes.dart';
import 'package:orthanc/window_status.dart';

final _theme = terminalThemeFor(TerminalColorScheme.dracula);

AccountQuota _quota({
  String mark = 'P',
  int fiveHour = 82,
  int sevenDay = 44,
  Duration age = Duration.zero,
}) => AccountQuota(
  account: 'account $mark',
  mark: mark,
  updatedAt: clock.now().subtract(age),
  fiveHour: QuotaWindow(remainingPercent: fiveHour),
  sevenDay: QuotaWindow(remainingPercent: sevenDay),
);

LocalServer _server(String label) =>
    LocalServer(label: label, uri: Uri.parse('http://localhost:1/$label'));

void main() {
  Future<List<Uri>> pump(
    WidgetTester tester,
    WindowStatus status, {
    double width = 1200,
    bool showsQuote = true,
  }) async {
    final opened = <Uri>[];
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = Size(width, 400);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              const Spacer(),
              StatusBar(
                status: ValueNotifier(status),
                theme: _theme,
                onOpen: opened.add,
                showsQuote: showsQuote,
              ),
            ],
          ),
        ),
      ),
    );
    return opened;
  }

  Color? inkOf(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style?.color;

  testWidgets('says so when there is nothing to show, at the same height', (
    tester,
  ) async {
    const expected = StatusBar.height;

    await pump(tester, const WindowStatus());

    expect(find.text('No servers running'), findsOneWidget);
    expect(find.text('No quota data'), findsOneWidget);
    expect(find.text('No weather data'), findsOneWidget);
    expect(tester.getSize(find.byType(StatusBar)).height, expected);
  });

  testWidgets('shows every account, each quota coloured by what is left', (
    tester,
  ) async {
    await pump(
      tester,
      WindowStatus(
        weather: 'sunny',
        quotas: [
          _quota(fiveHour: 50, sevenDay: 49),
          _quota(mark: 'W', fiveHour: 30, sevenDay: 29),
        ],
      ),
    );

    expect(inkOf(tester, '50%'), _theme.green);
    expect(inkOf(tester, '49%'), _theme.yellow);
    expect(inkOf(tester, '30%'), _theme.yellow);
    expect(inkOf(tester, '29%'), _theme.red);
    expect(find.byType(StatusGauge), findsNWidgets(4));
    expect(find.text('sunny'), findsOneWidget);
  });

  testWidgets('greys a stale quota and says how old it is', (tester) async {
    await pump(
      tester,
      WindowStatus(quotas: [_quota(age: const Duration(minutes: 47))]),
    );

    expect(find.text('47m ago'), findsOneWidget);
    expect(inkOf(tester, '82%'), inkOf(tester, '47m ago'));
  });

  testWidgets('opens the server that is clicked', (tester) async {
    final board = _server('Board');
    final expected = [board.uri];
    final opened = await pump(
      tester,
      WindowStatus(servers: [_server('Other'), board]),
    );

    await tester.tap(find.text('Board'));

    expect(opened, expected);
  });

  testWidgets('leaves the keyboard where it was when clicked', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              Focus(
                focusNode: node,
                autofocus: true,
                child: const Text('pane'),
              ),
              StatusBar(
                status: ValueNotifier(
                  WindowStatus(servers: [_server('Board')]),
                ),
                theme: _theme,
                onOpen: (_) {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Board'));
    await tester.pump();

    expect(node.hasFocus, isTrue);
  });

  testWidgets('moves servers with no room to a menu that opens them', (
    tester,
  ) async {
    final servers = [for (var i = 0; i < 7; i++) _server('A long name $i')];
    final expected = [servers.last.uri];
    final opened = await pump(
      tester,
      WindowStatus(servers: servers, quotas: [_quota()], weather: 'sunny'),
      width: 520,
    );
    expect(find.text('sunny'), findsNothing);
    expect(find.byType(StatusGauge), findsNothing);
    expect(find.text('82%'), findsOneWidget);
    expect(find.text('A long name 6'), findsNothing);

    await tester.tap(find.byKey(StatusBar.moreKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('A long name 6'));
    await tester.pumpAndSettle();

    expect(opened, expected);
  });

  testWidgets('cuts a long account name short, never its numbers', (
    tester,
  ) async {
    const widest = 80.0;
    final name = 'someone.with.a.long.name@example.com';

    await pump(tester, WindowStatus(quotas: [_quota(mark: name)]), width: 520);

    expect(tester.getSize(find.text(name)).width, lessThanOrEqualTo(widest));
    expect(find.text('82%'), findsOneWidget);
  });

  testWidgets('shows the quote dimmed, all of it on hover', (tester) async {
    final expected = 'Men, it has been a long war. ' * 12;

    await pump(tester, WindowStatus(quote: expected, quotas: [_quota()]));

    final text = tester.widget<Text>(find.text(expected));
    expect(text.overflow, TextOverflow.ellipsis);
    expect(text.style?.color, inkOf(tester, 'No weather data'));
    expect(find.byTooltip(expected), findsOneWidget);
  });

  testWidgets('keeps a quote clear of the servers and the quotas', (
    tester,
  ) async {
    const quote = 'So it begins.';

    await pump(
      tester,
      WindowStatus(
        quote: quote,
        servers: [_server('Board')],
        quotas: [_quota()],
      ),
    );

    final box = tester.getRect(find.text(quote));
    expect(box.left, greaterThan(tester.getRect(find.text('Board')).right));
    expect(box.right, lessThan(tester.getRect(find.text('P')).left));
  });

  testWidgets('leaves the quote out of a narrow window', (tester) async {
    const quote = 'So it begins.';

    await pump(
      tester,
      WindowStatus(quote: quote, quotas: [_quota()], weather: 'sunny'),
      // The weather and the gauges still fit here; the quote's room does not.
      width: 600,
    );

    expect(find.text('sunny'), findsOneWidget);
    expect(find.byType(StatusGauge), findsNWidgets(2));
    expect(find.text(quote), findsNothing);
  });

  testWidgets('leaves the quote out when it is switched off', (tester) async {
    const quote = 'So it begins.';

    await pump(tester, const WindowStatus(quote: quote), showsQuote: false);

    expect(find.text(quote), findsNothing);
  });

  testWidgets('overflows at no width', (tester) async {
    final status = WindowStatus(
      servers: [
        for (var i = 0; i < 7; i++) _server('DevTools · ${'x' * 40}$i'),
      ],
      quotas: [
        _quota(fiveHour: 0, sevenDay: 100, age: const Duration(hours: 2)),
        _quota(mark: 'W' * 40, fiveHour: 100, sevenDay: 100),
      ],
      weather: '☁️ 20°C 14km/h  🌇 17:09 🌕',
      quote: 'q' * 300,
    );
    final short = WindowStatus(
      servers: [_server('Board'), _server('Henneth')],
      quotas: status.quotas,
      weather: status.weather,
      quote: status.quote,
    );
    for (final status in [status, short, const WindowStatus()]) {
      for (var width = 80.0; width < 1800; width += 37) {
        await pump(tester, status, width: width);

        expect(tester.takeException(), isNull, reason: 'at $width');
      }
    }
  });
}
