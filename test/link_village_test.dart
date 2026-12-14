import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_display.dart';
import 'package:orthanc/link_village.dart';
import 'package:orthanc/link_village_art.dart';
import 'package:orthanc/link_villager_art.dart';
import 'package:orthanc/link_village_layout.dart';
import 'package:orthanc/link_village_life.dart';
import 'package:orthanc/program_status.dart';
import 'package:orthanc/settings.dart';
import 'package:orthanc/terminal_color_schemes.dart';

const _size = Size(900, 230);
const _seed = 7;
final _layout = VillageLayout.roll(_seed);

/// The trade whose building session [id] lives in.
VillageTrade _houseOf(String id) => _layout.houseOf(tradeOf(_seed, id)).trade;

/// A session whose trade has no building, so it lodges in another's.
String _lodger() {
  final built = {for (final b in _layout.buildings) b.trade};
  for (var id = 0; ; id++) {
    if (!built.contains(tradeOf(_seed, '$id'))) return '$id';
  }
}

/// A session of [trade].
String _ofTrade(VillageTrade trade) {
  for (var id = 0; ; id++) {
    if (tradeOf(_seed, '$id') == trade) return '$id';
  }
}

LinkMember _member(String id, [ProgramState state = ProgramState.working]) =>
    LinkMember(id: id, name: 'session $id', state: state);

Village _village(List<String> ids) =>
    Village(seed: _seed)..sync([for (final id in ids) _member(id)]);

/// Ids of two sessions that share a trade in [_seed]'s village.
(String, String) _sharingATrade() {
  final firstOf = <VillageTrade, String>{};
  for (var id = 0; ; id++) {
    final trade = tradeOf(_seed, '$id');
    final first = firstOf[trade];
    if (first != null) return (first, '$id');
    firstOf[trade] = '$id';
  }
}

void main() {
  _lifeTests();
  _nightTests();
  test('a click on a villager finds its session', () {
    const expected = '2';
    final village = _village(['1', '2', '3']);

    final found = village.memberAt(village.villagerAt('2', _size), _size);

    expect(found, expected);
  });

  test('a click on empty ground finds no one', () {
    const expected = null;
    final village = _village(['1', '2', '3']);

    final found = village.memberAt(const Offset(2, 2), _size);

    expect(found, expected);
  });

  test('villagers of one trade stand apart at its door', () {
    final expected = greaterThan(Village.villagerRadius * 2);
    final (a, b) = _sharingATrade();
    final village = _village([a, b]);

    final apart =
        (village.villagerAt(a, _size) - village.villagerAt(b, _size)).distance;

    expect(apart, expected);
  });

  test('a session that left is no longer found', () {
    const expected = null;
    final village = _village(['1', '2']);
    final where = village.villagerAt('2', _size);

    village.sync([_member('1')]);

    expect(village.memberAt(where, _size), expected);
  });

  test('paints a crowded village in a small pane without fault', () {
    final village = Village(seed: _seed)
      ..sync([
        for (var id = 0; id < 14; id++)
          _member('$id', ProgramState.values[id % ProgramState.values.length]),
      ])
      ..advance(const Duration(seconds: 1));
    final recorder = PictureRecorder();

    village.paint(
      Canvas(recorder),
      const Size(240, 90),
      LinkPalette.of(terminalThemeFor(TerminalColorScheme.defaultScheme)),
    );

    expect(recorder.endRecording(), isNotNull);
    village.dispose();
  });

  test('in a narrow pane the village is drawn smaller, its square in view', () {
    const expected = true;
    const narrow = Size(240, 90);
    final village = _village(['1']);

    final inView = (Offset.zero & narrow).contains(
      village.villagerAt('1', narrow),
    );

    expect(inView, expected);
  });

  test('a collapsed pane paints nothing, and does not fault', () {
    const expected = null;
    final village = Village(seed: _seed)..sync(_oneOfEachTrade());

    village.paint(
      Canvas(PictureRecorder()),
      Size.zero,
      LinkPalette.of(terminalThemeFor(TerminalColorScheme.defaultScheme)),
    );

    expect(village.ground, expected);
    village.dispose();
  });

  test('paints a villager of every trade at its door without fault', () {
    final village = Village(seed: _seed)..sync(_oneOfEachTrade());
    final recorder = PictureRecorder();

    village.paint(
      Canvas(recorder),
      Village.fullSize,
      LinkPalette.of(terminalThemeFor(TerminalColorScheme.defaultScheme)),
    );

    expect(recorder.endRecording(), isNotNull);
    village.dispose();
  });

  test('in a large pane the village keeps its full size', () {
    final village = _village(['1', '2']);
    final expected =
        village.villagerAt('2', Village.fullSize) -
        village.villagerAt('1', Village.fullSize);

    final apart =
        village.villagerAt('2', const Size(3000, 2000)) -
        village.villagerAt('1', const Size(3000, 2000));

    expect(apart, expected);
  });

  for (final pane in const [Size(1000, 230), Size(420, 230), Size(1600, 120)]) {
    test("every trade's villager, head and all, is in view at $pane", () {
      const expected = <String>[];
      final village = Village(seed: _seed)..sync(_oneOfEachTrade());

      final outside = [
        for (final id in _oneOfEachTrade().map((m) => m.id))
          if (!_inView(village.villagerAt(id, pane), pane)) id,
      ];

      expect(outside, expected);
      village.dispose();
    });
  }

  test('the ground is drawn once for a size, and again on a resize', () {
    const expected = (keptForSameSize: true, keptAfterResize: false);
    final village = _village(['1']);
    final palette = LinkPalette.of(
      terminalThemeFor(TerminalColorScheme.defaultScheme),
    );
    void paintAt(Size size) {
      final recorder = PictureRecorder();
      village.paint(Canvas(recorder), size, palette);
      recorder.endRecording().dispose();
    }

    paintAt(_size);
    final first = village.ground;
    paintAt(_size);
    final again = village.ground;
    paintAt(const Size(600, 230));

    expect((
      keptForSameSize: identical(first, again),
      keptAfterResize: identical(again, village.ground),
    ), expected);
    village.dispose();
  });

  group('names', () {
    final palette = LinkPalette.of(
      terminalThemeFor(TerminalColorScheme.defaultScheme),
    );

    test('only a blocked or failed villager is named', () {
      const expected = {'b', 'e'};
      final village = Village(seed: _seed)
        ..sync([
          _member('w', ProgramState.working),
          _member('b', ProgramState.blocked),
          _member('d', ProgramState.done),
          _member('e', ProgramState.error),
          _member('i', ProgramState.idle),
        ]);

      final named = village.nameRects(_size, palette).keys.toSet();

      expect(named, expected);
      village.dispose();
    });

    test('names never overlap, however crowded the door', () {
      const expected = <(String, String)>[];
      final village = Village(seed: _seed)
        ..sync([
          for (var id = 0; id < 14; id++) _member('$id', ProgramState.blocked),
        ]);

      final rects = village.nameRects(const Size(240, 90), palette);
      final clashes = [
        for (final a in rects.entries)
          for (final b in rects.entries)
            if (a.key.compareTo(b.key) < 0 && a.value.overlaps(b.value))
              (a.key, b.key),
      ];

      expect(clashes, expected);
      village.dispose();
    });
  });

  group('unoverlapped', () {
    test('steps a label down clear of one already placed', () {
      const expected = [
        Rect.fromLTWH(0, 0, 40, 10),
        Rect.fromLTWH(10, 11, 40, 10),
      ];

      final placed = unoverlapped(const [
        Rect.fromLTWH(0, 0, 40, 10),
        Rect.fromLTWH(10, 2, 40, 10),
      ], gap: 1);

      expect(placed, expected);
    });

    test('leaves labels that do not meet where they are', () {
      const expected = [
        Rect.fromLTWH(0, 0, 40, 10),
        Rect.fromLTWH(60, 0, 40, 10),
      ];

      final placed = unoverlapped(expected, gap: 1);

      expect(placed, expected);
    });
  });

  test('paints nothing outside its pane, however short', () async {
    const expected = 0;
    const pane = Size(300, 60);
    final village = _village(['1']);
    final recorder = PictureRecorder();

    village.paint(
      Canvas(recorder),
      pane,
      LinkPalette.of(terminalThemeFor(TerminalColorScheme.defaultScheme)),
    );
    final image = await recorder.endRecording().toImage(300, 120);
    final pixels = (await image.toByteData())!;
    var painted = 0;
    for (var y = pane.height.toInt(); y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        if (pixels.getUint8((y * image.width + x) * 4 + 3) > 0) painted++;
      }
    }

    expect(painted, expected);
    village.dispose();
  });

  group('what floats over a villager', () {
    final palette = LinkPalette.of(
      terminalThemeFor(TerminalColorScheme.defaultScheme),
    );

    /// How many pixels of exactly [colour] a village of one session in
    /// [state] paints in the column over that session's head.
    Future<int> overHead(ProgramState state, Color colour) async {
      final village = Village(seed: _seed)..sync([_member('1', state)]);
      final feet = village.villagerAt('1', _size);
      final recorder = PictureRecorder();
      village.paint(Canvas(recorder), _size, palette);
      final image = await recorder.endRecording().toImage(
        _size.width.toInt(),
        _size.height.toInt(),
      );
      final pixels = (await image.toByteData())!;
      final target = colour.toARGB32();
      var count = 0;
      for (var y = 0; y < feet.dy.toInt(); y++) {
        for (var x = feet.dx.toInt() - 10; x < feet.dx.toInt() + 10; x++) {
          final i = (y * image.width + x) * 4;
          final argb =
              pixels.getUint8(i + 3) << 24 |
              pixels.getUint8(i) << 16 |
              pixels.getUint8(i + 1) << 8 |
              pixels.getUint8(i + 2);
          if (argb == target) count++;
        }
      }
      village.dispose();
      return count;
    }

    test('a blocked villager wears a ? in the blocked colour', () async {
      final expected = greaterThan(0);

      final marked = await overHead(ProgramState.blocked, palette.blocked);

      expect(marked, expected);
    });

    test('a failed villager wears a ! in the error colour', () async {
      final expected = greaterThan(0);

      final marked = await overHead(ProgramState.error, palette.error);

      expect(marked, expected);
    });

    test('a working villager wears neither', () async {
      const expected = (blocked: 0, error: 0);

      final marked = (
        blocked: await overHead(ProgramState.working, palette.blocked),
        error: await overHead(ProgramState.working, palette.error),
      );

      expect(marked, expected);
    });
  });

  test('a long name is cut short, not left to run on', () {
    // Ninety for the name, six for its padding, and a hair for rounding.
    const rounding = .001;
    final expected = lessThanOrEqualTo(90 + 6 + rounding);
    final village = Village(seed: _seed)
      ..sync([
        LinkMember(
          id: '1',
          name: 'a-very-long-project-name-that-runs-on-and-on' * 3,
          state: ProgramState.blocked,
        ),
      ]);

    final width = village
        .nameRects(
          _size,
          LinkPalette.of(terminalThemeFor(TerminalColorScheme.defaultScheme)),
        )['1']!
        .width;

    expect(width, expected);
    village.dispose();
  });

  test('a villager left behind paints on without its name', () {
    const expected = <String>{};
    final palette = LinkPalette.of(
      terminalThemeFor(TerminalColorScheme.defaultScheme),
    );
    final village = Village(seed: _seed)
      ..sync([_member('1', ProgramState.blocked)])
      ..paint(Canvas(PictureRecorder()), _size, palette)
      ..sync([]);

    village.paint(Canvas(PictureRecorder()), _size, palette);

    expect(village.nameRects(_size, palette).keys.toSet(), expected);
    village.dispose();
  });
}

/// One working session for each trade, found by trying ids in turn.
List<LinkMember> _oneOfEachTrade() {
  final byTrade = <VillageTrade, LinkMember>{};
  for (var n = 0; byTrade.length < VillageTrade.values.length; n++) {
    byTrade.putIfAbsent(
      tradeOf(_seed, '$n'),
      () => _member('$n', ProgramState.working),
    );
  }
  return [...byTrade.values];
}

/// Whether a villager whose feet stand at [feet] shows whole in [pane]:
/// feet, and its head above them, drawn at most at full size.
bool _inView(Offset feet, Size pane) {
  final area = Offset.zero & pane;
  return area.contains(feet) &&
      area.contains(feet.translate(0, -VillagerArt.height * _scaleIn(pane)));
}

double _scaleIn(Size pane) => [
  pane.width / Village.fullSize.width,
  pane.height / Village.fullSize.height,
  1.0,
].reduce(min);

void _lifeTests() {
  group('life', () {
    const second = Duration(seconds: 1);

    test('a working villager goes out on an errand in time', () {
      const expected = true;
      final village = _village(['1']);
      final home = village.villagerAt('1', _size);

      var wentOut = false;
      for (var t = 0; t < 120 && !wentOut; t++) {
        village.advance(second);
        wentOut = village.villagerAt('1', _size) != home;
      }

      expect(wentOut, expected);
      village.dispose();
    });

    test('an answer flashes, and the flash fades', () {
      const expected = (flashing: true, faded: true);
      final village = _village(['1'])..answer('1');

      final flashing = village.flashOf('1') > 0;
      village.advance(const Duration(seconds: 3));

      expect((flashing: flashing, faded: village.flashOf('1') == 0), expected);
      village.dispose();
    });

    test('each answer leaves an item at the door, up to seven', () {
      const expected = (afterOne: 1, afterNine: Village.pileLimit);
      final village = _village(['1'])..answer('1');
      final afterOne = village.pileOf(tradeOf(_seed, '1'));

      for (var k = 0; k < 8; k++) {
        village.answer('1');
      }

      expect((
        afterOne: afterOne,
        afterNine: village.pileOf(tradeOf(_seed, '1')),
      ), expected);
      village.dispose();
    });

    test("a lodger's answer piles goods at the house it lodges in", () {
      const expected = 1;
      final id = _lodger();
      final village = _village([id])..answer(id);

      final piled = village.pileOf(_houseOf(id));

      expect(piled, expected);
      village.dispose();
    });

    test('a lodger stands apart from its host at the door', () {
      final expected = greaterThan(Village.villagerRadius * 2);
      final lodger = _lodger();
      final host = _ofTrade(_houseOf(lodger));
      final village = _village([lodger, host]);

      final apart =
          (village.villagerAt(lodger, _size) - village.villagerAt(host, _size))
              .distance;

      expect(apart, expected);
      village.dispose();
    });

    test('an answer for a session not in the village leaves nothing', () {
      const expected = 0;
      final village = _village(['1'])..answer('ghost');

      final piled = VillageTrade.values.map(village.pileOf).reduce(max);

      expect(piled, expected);
      village.dispose();
    });

    test('only a trade with a failed session goes dark', () {
      final expected = {_houseOf('2')};
      final village = Village(seed: _seed)
        ..sync([_member('1'), _member('2', ProgramState.error)]);

      final dark = village.darkTrades;

      expect(dark, expected);
      village.dispose();
    });

    test('a long pause moves a walking villager no more than a second', () {
      final expected = lessThanOrEqualTo(VillagerWalk.speed + 1e-9);
      final village = Village(seed: _seed, random: Random(1))
        ..sync([_member('1', ProgramState.done)]);
      final home = village.walkOf('1');
      for (var t = 0; t < 60 && village.walkOf('1') == home; t++) {
        village.advance(second);
      }
      final before = village.walkOf('1');

      village.advance(const Duration(minutes: 10));

      expect(before, isNot(home));
      expect((village.walkOf('1') - before).distance, expected);
      village.dispose();
    });

    test('a villager at home is drawn after its own building', () {
      const expected = <String>[];
      final members = _oneOfEachTrade();
      final village = Village(seed: _seed)..sync(members);
      final order = village.drawOrder;

      final hidden = [
        for (final m in members)
          if (order.indexOf(m.id) <
              order.indexWhere(
                (p) => p is VillageBuilding && p.trade == _houseOf(m.id),
              ))
            '${tradeOf(_seed, m.id)}',
      ];

      expect(hidden, expected);
      village.dispose();
    });

    test('a torch by a door is drawn in front of its building', () {
      const expected = <String>[];
      final village = Village(seed: _seed);
      final order = village.drawOrder;
      final buildings = order.whereType<VillageBuilding>().toList();

      final hidden = [
        for (final b in buildings)
          if (order.indexOf(VillageTile(b.door.x - 1, b.door.y)) <
              order.indexOf(b))
            '${b.trade}',
      ];

      expect(hidden, expected);
      village.dispose();
    });

    test('five villagers at one door are all drawn after its building', () {
      const expected = <String>[];
      final ids = _ofATrade(5);
      final village = Village(seed: _seed)
        ..sync([for (final id in ids) _member(id, ProgramState.idle)]);
      final order = village.drawOrder;
      final house = order.indexWhere(
        (p) => p is VillageBuilding && p.trade == _houseOf(ids.first),
      );

      final hidden = [
        for (final id in ids)
          if (order.indexOf(id) < house) id,
      ];

      expect(hidden, expected);
      village.dispose();
    });

    test("no light pools before a failed trade's door", () {
      final expected = (dark: _houseOf('1'), lit: _layout.buildings.length - 1);
      final village = Village(seed: _seed)
        ..sync([_member('1', ProgramState.error)]);

      final lit = village.litDoors;

      expect((
        dark: _layout.buildings
            .map((b) => b.trade)
            .firstWhere((t) => !lit.contains(t)),
        lit: lit.length,
      ), expected);
      village.dispose();
    });

    test('three idle villagers of one trade stand apart at its door', () {
      final expected = everyElement(greaterThan(Village.villagerRadius * 2));
      final ids = _threeOfATrade();
      final village = Village(seed: _seed)
        ..sync([_member(ids.first, ProgramState.idle)]);

      village.sync([for (final id in ids) _member(id, ProgramState.idle)]);
      final at = [for (final id in ids) village.villagerAt(id, _size)];

      expect([(at[0] - at[1]).distance, (at[1] - at[2]).distance], expected);
      village.dispose();
    });

    test('a session that leaves takes its walk with it', () {
      final expected = throwsA(isA<TypeError>());
      final village = _village(['1'])..sync([]);

      expect(() => village.walkOf('1'), expected);
      village.dispose();
    });

    test('paints a dark, smoking, well-stocked village without fault', () {
      final village = Village(seed: _seed)
        ..sync([_member('1', ProgramState.error), _member('2')]);
      for (var k = 0; k < 9; k++) {
        village.answer('2');
      }
      village.advance(const Duration(milliseconds: 300));
      final recorder = PictureRecorder();

      village.paint(
        Canvas(recorder),
        Village.fullSize,
        LinkPalette.of(terminalThemeFor(TerminalColorScheme.defaultScheme)),
      );

      expect(recorder.endRecording(), isNotNull);
      village.dispose();
    });
  });
}

void _nightTests() {
  final palette = LinkPalette.of(
    terminalThemeFor(TerminalColorScheme.defaultScheme),
  );

  test('a working villager is named while the pointer rests on it', () {
    const expected = (resting: ['1'], gone: <String>[]);
    final village = _village(['1'])..hover('1');

    final resting = village.nameRects(_size, palette).keys.toList();
    village.hover(null);
    final gone = village.nameRects(_size, palette).keys.toList();

    expect(resting, expected.resting);
    expect(gone, expected.gone);
    village.dispose();
  });

  test('a session that leaves while hovered is no longer named', () {
    const expected = <String>{};
    final village = _village(['1'])..hover('1');

    village.sync([]);

    expect(village.nameRects(_size, palette).keys.toSet(), expected);
    village.dispose();
  });

  test("the pane's corners fall darker than the night itself", () async {
    final expected = lessThan(_nightBrightness);
    final village = Village(seed: _seed);

    final corner = await _brightnessAt(village, palette, Offset.zero);

    expect(corner, expected);
    village.dispose();
  });

  test('the light about each torch flickers, out of step with the next', () {
    const expected = (flickers: true, outOfStep: true);

    final now = VillageArt.torchLight(clock: 1, torch: 0);
    final later = VillageArt.torchLight(clock: 1.17, torch: 0);
    final next = VillageArt.torchLight(clock: 1, torch: 1);

    expect((flickers: now != later, outOfStep: now != next), expected);
  });
}

/// The night's own colour (`_night` in link_village_art.dart, 0xFF0D0F0C),
/// summed over red, green and blue.
const _nightBrightness = 0x0D + 0x0F + 0x0C;

Future<List<int>> _pixelsOf(Village village, LinkPalette palette) async {
  final recorder = PictureRecorder();
  village.paint(Canvas(recorder), _size, palette);
  final image = await recorder.endRecording().toImage(
    _size.width.toInt(),
    _size.height.toInt(),
  );
  return (await image.toByteData())!.buffer.asUint8List();
}

Future<int> _brightnessAt(
  Village village,
  LinkPalette palette,
  Offset at,
) async {
  final pixels = await _pixelsOf(village, palette);
  final i = (at.dy.toInt() * _size.width.toInt() + at.dx.toInt()) * 4;
  return pixels[i] + pixels[i + 1] + pixels[i + 2];
}

/// Three session ids that share a trade.
List<String> _threeOfATrade() => _ofATrade(3);

/// [count] session ids that share a trade, found by trying ids in turn.
List<String> _ofATrade(int count) {
  final byTrade = <VillageTrade, List<String>>{};
  for (var n = 0; ; n++) {
    final ids = byTrade.putIfAbsent(tradeOf(_seed, '$n'), () => [])..add('$n');
    if (ids.length == count) return ids;
  }
}
