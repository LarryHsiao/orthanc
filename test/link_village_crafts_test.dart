import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_village_art.dart';
import 'package:orthanc/link_village_layout.dart';
import 'package:orthanc/link_villager_art.dart';
import 'package:orthanc/program_status.dart';

const _canvasSize = 160;
const _feet = Offset(80, 100);

/// Every new trade's main prop stands this far right of its door, or more.
const _mainPropFrom = 15;

/// The six trades the village began with, dressed before these.
const _firstSix = {
  VillageTrade.smith,
  VillageTrade.merchant,
  VillageTrade.mage,
  VillageTrade.healer,
  VillageTrade.scribe,
  VillageTrade.guard,
};

/// The trades the crafts dress.
final _newTrades = VillageTrade.values.where((t) => !_firstSix.contains(t));

/// The bytes of [draw] painted onto a small canvas.
Future<List<int>> _pixels(void Function(Canvas) draw) async {
  final recorder = PictureRecorder();
  draw(Canvas(recorder));
  final image = await recorder.endRecording().toImage(_canvasSize, _canvasSize);
  return (await image.toByteData())!.buffer.asUint8List();
}

Future<List<int>> _villager(VillageTrade trade, double clock) => _pixels(
  (canvas) => VillagerArt.paint(
    canvas,
    _feet,
    trade: trade,
    state: ProgramState.working,
    clock: clock,
    phase: 0,
    random: Random(1),
  ),
);

/// A building of [trade] whose door's middle lands near the canvas middle.
VillageBuilding _building(VillageTrade trade) =>
    VillageBuilding(trade, const VillageTile(0, 0), row: 0, lot: 0);

/// Whether any pixel of [rgba] right of column [from] is painted.
bool _paintedRightOf(List<int> rgba, int from) {
  for (var y = 0; y < _canvasSize; y++) {
    for (var x = from; x < _canvasSize; x++) {
      if (rgba[(y * _canvasSize + x) * 4 + 3] != 0) return true;
    }
  }
  return false;
}

void main() {
  test('every trade dresses its villager its own way', () async {
    final expected = VillageTrade.values.length;

    final looks = {
      for (final trade in VillageTrade.values)
        (await _villager(trade, 0)).join(','),
    };

    expect(looks.length, expected);
  });

  test('every new trade keeps its main prop beside its door', () async {
    const expected = <VillageTrade>[];

    final bare = [
      for (final trade in _newTrades)
        if (!_paintedRightOf(
          await _pixels((canvas) {
            final b = _building(trade);
            final door = villageTileMiddle(b.door);
            canvas.translate(_feet.dx - door.dx, _feet.dy - door.dy);
            VillageArt.yard(canvas, b);
          }),
          _feet.dx.toInt() + _mainPropFrom,
        ))
          trade,
    ];

    expect(bare, expected);
  });

  test('every new trade moves while it works', () async {
    const expected = <VillageTrade>[];

    final still = [
      for (final trade in _newTrades)
        if ((await _villager(trade, 0)).join(',') ==
            (await _villager(trade, .4)).join(','))
          trade,
    ];

    expect(still, expected);
  });
}
