import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_display.dart';
import 'package:orthanc/link_power_grid.dart';
import 'package:orthanc/program_status.dart';
import 'package:orthanc/settings.dart';
import 'package:orthanc/terminal_color_schemes.dart';

const _second = Duration(seconds: 1);
const _size = Size(1060, 200);

LinkMember _member(String id, ProgramState state) =>
    LinkMember(id: id, name: 'session $id', state: state);

PowerGrid _wired(List<LinkMember> members) =>
    PowerGrid(random: Random(7))..sync(members);

/// [grid] after [seconds] one-second steps.
PowerGrid _after(PowerGrid grid, int seconds) {
  for (var k = 0; k < seconds; k++) {
    grid.advance(_second);
  }
  return grid;
}

void main() {
  test('more working sessions light more of the city', () {
    const expected = true;
    List<LinkMember> roster(int working) => [
      for (var i = 0; i < 10; i++)
        _member('$i', i < working ? ProgramState.working : ProgramState.idle),
    ];

    final one = _after(_wired(roster(1)), 10);
    final three = _after(_wired(roster(3)), 10);

    expect(three.lit > one.lit, expected);
  });

  test('a district lights as much as its state powers', () {
    const expected = .55;
    final grid = _wired([_member('a', ProgramState.working)]);

    grid.sync([_member('a', ProgramState.done)]);

    expect(_after(grid, 10).power('a'), closeTo(expected, .001));
  });

  test('a failed district goes dark', () {
    const expected = 0.0;
    final grid = _wired([_member('a', ProgramState.working)]);

    grid.sync([_member('a', ProgramState.error)]);

    expect(_after(grid, 10).power('a'), closeTo(expected, .001));
  });

  test('a working generator turns faster than a finished one', () {
    const expected = true;
    final grid = _wired([
      _member('w', ProgramState.working),
      _member('d', ProgramState.done),
    ]);

    _after(grid, 1);

    expect(grid.spin('w') > grid.spin('d'), expected);
  });

  test('an idle generator stands still', () {
    const expected = 0.0;
    final grid = _wired([_member('a', ProgramState.idle)]);

    expect(_after(grid, 3).spin('a'), expected);
  });

  test('every district has three to five towers', () {
    const expected = true;
    final grid = _wired([
      for (var i = 0; i < 20; i++) _member('$i', ProgramState.idle),
    ]);

    expect(
      [
        for (var i = 0; i < 20; i++) grid.towers('$i'),
      ].every((n) => n >= 3 && n <= 5),
      expected,
    );
  });

  test('an answer counts for its session', () {
    const expected = 2;
    final grid = _wired([_member('a', ProgramState.working)]);

    grid
      ..answer('a')
      ..answer('a');

    expect(grid.answers('a'), expected);
  });

  test('an answer for a session not linked is ignored', () {
    const expected = 0;
    final grid = _wired([_member('a', ProgramState.working)]);

    grid.answer('gone');

    expect(grid.answers('a'), expected);
  });

  test('a session keeps its district across a sync', () {
    const expected = (towers: true, answers: 1);
    final grid = _wired([_member('a', ProgramState.working)]);
    final towers = grid.towers('a');
    grid.answer('a');

    grid.sync([
      _member('b', ProgramState.idle),
      _member('a', ProgramState.done),
    ]);

    expect((
      towers: grid.towers('a') == towers,
      answers: grid.answers('a'),
    ), expected);
  });

  test('a point in a district finds its session', () {
    const expected = 'b';
    final grid = _wired([
      _member('a', ProgramState.working),
      _member('b', ProgramState.idle),
      _member('c', ProgramState.done),
    ]);

    expect(grid.memberAt(grid.lotOf('b', _size).center, _size), expected);
  });

  test('a point beside the city finds no session', () {
    const expected = null;
    final grid = _wired([_member('a', ProgramState.working)]);

    expect(grid.memberAt(const Offset(4, 100), _size), expected);
  });

  test('districts grow no wider than the widest lot', () {
    const expected = PowerGrid.maxLot;
    final grid = _wired([_member('a', ProgramState.working)]);

    expect(grid.lotOf('a', _size).width, expected);
  });

  testWidgets('paints an overflowing roster without fault', (tester) async {
    const expected = null;
    final grid = _wired([
      for (var i = 0; i < 14; i++)
        LinkMember(
          id: '$i',
          name: 'a session name long enough to need an ellipsis $i',
          state: ProgramState.values[i % ProgramState.values.length],
        ),
    ]);
    grid
      ..answer('0')
      ..hover('6');
    for (var k = 0; k < 3; k++) {
      grid.advance(const Duration(milliseconds: 300));
      final recorder = PictureRecorder();
      grid.paint(
        Canvas(recorder),
        const Size(560, 200),
        LinkPalette.of(terminalThemeFor(TerminalColorScheme.defaultScheme)),
      );
      recorder.endRecording().dispose();
    }
    grid.dispose();

    expect(tester.takeException(), expected);
  });
}
