import 'dart:math';
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'link_cat_art.dart';
import 'link_cat_bar.dart';
import 'link_cat_coat.dart';
import 'link_cat_floor.dart';
import 'link_cat_life.dart';
import 'link_cat_pixels.dart';
import 'link_cat_room.dart';
import 'link_cat_treats.dart';
import 'link_display.dart';
import 'program_status.dart';

/// A cat's room: a wooden floor under a bar with a name and a line for
/// each session, the line telling its state. The cat lives on the floor as
/// [CatLife] has it, and each answer drops it a helping of kibble from its
/// session's line — or, the longer it worked, a fish or yarn, or a mouse.
/// It calls for a session that is blocked, and takes fright when one fails.
class CatHome implements LinkDisplay {
  CatHome({required CatCoat coat, Random? random})
    : this._(coat, random ?? Random());

  CatHome._(this.coat, this._random) : _life = CatLife(_random);

  /// Under this height the lamp and the plant are drawn smaller.
  static const _lowRoom = 150.0;
  static const _smallFurniture = 2.0;
  static const _fullFurniture = 3.0;
  static const _shadow = Color(0x59000000);

  /// How tall a shadow is beside how wide.
  static const _shadowFlat = .2;
  static const _furnitureShadow = 5.0;

  /// Where each piece of a spilt helping lies, in pixels from its middle.
  static const _crumbs = [
    Offset.zero,
    Offset(-4, -1),
    Offset(4, 1),
    Offset(-2, 2),
    Offset(3, -2),
    Offset(-6, 1),
    Offset(7, 0),
    Offset(1, 3),
  ];

  /// How much closer the pieces lie down the floor than across it.
  static const _crumbFlat = .6;
  static const _crumbLit = Color(0xFFD39A52);
  static const _crumbShade = Color(0xFF8A5A28);

  /// How close together the pieces are while they fall.
  static const _fallingSpread = .35;

  /// An answer that took [_fishWork] drops a fish or a ball of yarn, and one
  /// that took [_mouseWork] a mouse.
  static const _fishWork = Duration(minutes: 2);
  static const _mouseWork = Duration(minutes: 10);

  /// A treat falls from this far below the line, so it covers no name.
  static const _fallRoom = 14.0;
  static const _fallingShadow = 6.0;
  static const _leastTreat = 2.0;

  /// The shadow of a treat on the floor that is more than crumbs.
  static const _treatShadow = 5.0;
  static const _mouseStepsASecond = 14;

  /// The stars over a caught mouse go round in an oval of this reach, so
  /// far above its feet in its own pixels.
  static const _stars = 3;
  static const _starOrbit = Size(16, 5);
  static const _starsAbove = 5.0;
  static const _starsClear = 6.0;
  static const _starPace = 5.0;
  static const _star = Color(0xFFFFE27A);

  static const _dust = Color(0xFFD6C4B0);
  static const _dustSpecks = 6;
  static const _dustReach = 22.0;
  static const _dustAlpha = .7;
  static const _speck = Size.square(4);
  static const _dustRise = 7.0;
  static const _heartRise = 18.0;
  static const _heartScale = 3.0;

  /// How far over the empty place a heart starts.
  static const _heartStart = 15.0;
  static const _snoreEvery = 2.5;
  static const _snoreRise = 14.0;
  static const _snoreScale = 2.0;

  /// Where the first `z` is, ahead of the sleeping cat and above its feet,
  /// in the cat's pixels.
  static const _snoreAhead = 8.0;
  static const _snoreAbove = 14.0;
  static const _snoreDrift = 8.0;

  /// The cat calls out on these first beats of a cry. The word is behind
  /// its head, whose back is so far from the middle of its drawing and which
  /// is so far above its feet, in the cat's pixels.
  static const _cryBeats = CatArt.beats ~/ 2;
  static const _wordBehind = 7.0;
  static const _wordAbove = 18.0;
  static const _wordScale = 2.0;

  /// The least room round the word, in logical pixels.
  static const _wordGap = 4.0;
  static const _catShadow = 11.0;

  /// The shadow while a run has the cat off the floor, from the beat after
  /// [_lastGrounded] on.
  static const _aloftShadow = 9.0;
  static const _lastGrounded = 4;

  /// How much of the shadow goes for each pixel of a leap.
  static const _shadowLift = .07;

  /// What the cat wears.
  final CatCoat coat;
  final Random _random;
  final CatLife _life;

  /// The cat's drawings, each baked the first time it is shown.
  final _drawings = <(CatPose, int, CatView), Image>{};
  late final Image _heart = _heartArt.bake();
  late final Image _snore = _snoreArt.bake();
  late final Image _word = _wordArt.bake();

  late final Image _fish = _fishArt.bake();

  /// The ball of yarn at each quarter of a turn.
  late final List<Image> _yarn = [
    for (var art = _yarnArt, k = 0; k < 4; art = _turned(art), k++) art.bake(),
  ];
  late final List<Image> _mice = [for (final art in _mouseArt) art.bake()];

  final _bar = CatBar();
  late final Image _lamp = catLampArt.bake();
  late final Image _plant = catPlantArt.bake();
  CatRoom? _room;
  Image? _floor;
  double _clock = 0;

  /// What each session was doing at the last [sync].
  var _states = <String, ProgramState>{};

  @override
  void sync(List<LinkMember> members) {
    _bar.sync(members);
    _life
      ..astir = members.any((member) => member.state == ProgramState.working)
      ..callers = {
        for (final (index, member) in members.indexed)
          if (member.state == ProgramState.blocked)
            member.id: _bar.shareOf(index),
      };
    for (final (index, member) in members.indexed) {
      if (_hasJustFailed(member)) _life.scare(_bar.shareOf(index));
    }
    _states = {for (final member in members) member.id: member.state};
  }

  /// Whether [member] failed since the last [sync]; one that had failed
  /// before it was linked is old news.
  bool _hasJustFailed(LinkMember member) =>
      member.state == ProgramState.error &&
      (_states[member.id] ?? ProgramState.error) != ProgramState.error;

  @override
  void answer(String id, {Duration took = Duration.zero}) {
    final index = _bar.indexOf(id);
    if (index < 0) return;
    final along = _bar.shareOf(index);
    if (took >= _mouseWork) return _life.dropMouse(along);
    if (took < _fishWork) return _life.drop(along);
    _random.nextBool() ? _life.dropFish(along) : _life.dropYarn(along);
  }

  /// Which treat is where, and where the cat is, for tests.
  @visibleForTesting
  CatLife get life => _life;

  @override
  void advance(Duration elapsed) {
    final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    _clock += seconds;
    // Until the first picture there is no floor to walk on.
    if (_room case final room?) _life.advance(seconds, room);
  }

  /// The room for a pane of [size], laid out again only when that changes.
  CatRoom _roomFor(Size size) {
    if (_room case final kept? when kept.size == size) return kept;
    _floor?.dispose();
    _floor = null;
    return _room = CatRoom(size);
  }

  @override
  void paint(Canvas canvas, Size size, LinkPalette palette) {
    if (size.isEmpty) return;
    final room = _roomFor(size);
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    _paintFloor(canvas, room);
    _paintStanding(canvas, room);
    _paintMoments(canvas, room);
    _bar.paint(canvas, size.width, palette, _clock);
    canvas.restore();
  }

  void _paintFloor(Canvas canvas, CatRoom room) {
    if (room.size.height <= CatRoom.barHeight) return;
    final floor = _floor ??= CatFloor(room).bake();
    paintPixels(
      canvas,
      floor,
      const Offset(0, CatRoom.barHeight) &
          Size(floor.width * CatFloor.cell, floor.height * CatFloor.cell),
    );
  }

  /// What stands on the floor, the farthest first, so the nearer covers
  /// what is behind it.
  void _paintStanding(Canvas canvas, CatRoom room) {
    final plant = CatFloor.plantIn(room);
    final lamp = CatFloor.lampIn(room);
    final standing = [
      (plant.dy, () => _paintFurniture(canvas, room, _plant, plant)),
      (lamp.dy, () => _paintFurniture(canvas, room, _lamp, lamp)),
      (room.at(_life.spot).dy, () => _paintCat(canvas, room)),
      for (final treat in _life.treats)
        (room.at(treat.spot).dy, () => _paintTreat(canvas, room, treat)),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    for (final (_, paint) in standing) {
      paint();
    }
  }

  void _paintCat(Canvas canvas, CatRoom room) {
    final at = room.at(_life.spot);
    final scale = room.scale;
    final ahead = _life.facesRight ? 1 : -1;
    final behind = _life.pose.sits ? CatRoom.sitsBack * scale * ahead : 0;
    final aloft = _life.pose == CatPose.run && _life.beat > _lastGrounded;
    final lift = _life.lift;
    final reach =
        (aloft ? _aloftShadow : _catShadow) * scale * (1 - lift * _shadowLift);
    _paintShadow(canvas, at.translate(-1.0 * behind, 0), reach);
    final key = (_life.pose, _life.beat, _life.view);
    final drawing = _drawings.putIfAbsent(
      key,
      () => CatArt.of(key.$1, key.$2, key.$3, coat).bake(),
    );
    standPixels(
      canvas,
      drawing,
      at.translate(0, (1 - lift) * scale),
      scale,
      mirrored: !_life.facesRight,
    );
    if (_life.pose == CatPose.sleep) _paintSnore(canvas, at, scale, ahead);
    if (_life.pose == CatPose.meow && _life.beat < _cryBeats) {
      _paintWord(canvas, room, at, ahead);
    }
  }

  /// What the cat calls out, behind its head, clear of the bar and of the
  /// sides of the pane.
  void _paintWord(Canvas canvas, CatRoom room, Offset at, int ahead) {
    final half = _word.width * _wordScale / 2;
    final behind = _wordBehind * room.scale + _wordGap + half;
    final least = half + _wordGap;
    final most = max(room.size.width - least, least);
    final x = (at.dx - ahead * behind).clamp(least, most);
    final top = CatRoom.barHeight + _wordGap + _word.height * _wordScale;
    final y = max(at.dy - _wordAbove * room.scale, top);
    standPixels(canvas, _word, Offset(x, y), _wordScale);
  }

  /// A `z` rising from the sleeping cat's head and fading.
  void _paintSnore(Canvas canvas, Offset at, double scale, int ahead) {
    final risen = _life.clock / _snoreEvery % 1;
    standPixels(
      canvas,
      _snore,
      at.translate(
        ahead * (_snoreAhead * scale + risen * _snoreDrift),
        -_snoreAbove * scale - risen * _snoreRise,
      ),
      _snoreScale,
      opacity: 1 - risen,
    );
  }

  void _paintTreat(Canvas canvas, CatRoom room, Treat treat) {
    final land = room.at(treat.spot);
    final scale = max(room.scale - 1, _leastTreat);
    final at = _fallingAt(land, treat, room);
    if (!treat.landed) {
      final reach = _fallingShadow * scale * treat.fallen;
      _paintShadow(canvas, Offset(at.dx, land.dy), reach);
    } else if (treat is! Kibble) {
      _paintShadow(canvas, at, _treatShadow * scale);
    }
    switch (treat) {
      case Kibble():
        _paintKibble(canvas, treat, at, scale);
      case Fish():
        _paintFish(canvas, treat, at, scale);
      case Yarn():
        final drawing = _yarn[treat.turns % _yarn.length];
        standPixels(canvas, drawing, at, room.scale);
      case Mouse():
        _paintMouse(canvas, treat, at, scale);
    }
  }

  /// What is left of [fish], which is the end the cat began beside.
  void _paintFish(Canvas canvas, Fish fish, Offset at, double scale) {
    final Size(:width, :height) =
        Size(_fish.width.toDouble(), _fish.height.toDouble()) * scale;
    final eaten = width * (1 - fish.left);
    final rest = Rect.fromLTWH(
      at.dx.roundToDouble() -
          width / 2 +
          (fish.leftEndLast ?? true ? 0 : eaten),
      at.dy.roundToDouble() - height,
      width - eaten,
      height,
    );
    canvas
      ..save()
      ..clipRect(rest);
    standPixels(canvas, _fish, at, scale);
    canvas.restore();
  }

  void _paintMouse(Canvas canvas, Mouse mouse, Offset at, double scale) {
    final beat = mouse.running ? (_clock * _mouseStepsASecond).floor() : 0;
    final drawing = _mice[beat % _mice.length];
    standPixels(canvas, drawing, at, scale, mirrored: !mouse.facesRight);
    if (!mouse.caught) return;
    _paintStars(canvas, at.translate(0, -_starsAbove * scale - _starsClear));
  }

  void _paintStars(Canvas canvas, Offset middle) {
    final paint = Paint()..color = _star;
    for (var k = 0; k < _stars; k++) {
      final angle = _clock * _starPace + k * 2 * pi / _stars;
      final at = Offset(
        (middle.dx + cos(angle) * _starOrbit.width).roundToDouble(),
        (middle.dy + sin(angle) * _starOrbit.height).roundToDouble(),
      );
      canvas
        ..drawRect(Rect.fromCenter(center: at, width: 6, height: 2), paint)
        ..drawRect(Rect.fromCenter(center: at, width: 2, height: 6), paint);
    }
  }

  void _paintKibble(Canvas canvas, Kibble helping, Offset at, double scale) {
    final spread = helping.landed ? scale : scale * _fallingSpread;
    final pieces = (_crumbs.length * helping.left).ceil();
    for (final crumb in _crumbs.take(pieces)) {
      _paintCrumb(
        canvas,
        at.translate(crumb.dx * spread, crumb.dy * spread * _crumbFlat),
        scale,
      );
    }
  }

  /// Where [treat] is on its way to [land], gathering speed as it falls.
  Offset _fallingAt(Offset land, Treat treat, CatRoom room) {
    final fallen = treat.fallen;
    // Yarn is the only treat too tall for the usual room.
    final clear = treat is Yarn ? _yarnArt.rows.length * room.scale : _fallRoom;
    final from = Offset(
      CatRoom.along(treat.from, room.size.width),
      min(CatRoom.barHeight + clear, land.dy),
    );
    return Offset(
      from.dx + (land.dx - from.dx) * fallen,
      from.dy + (land.dy - from.dy) * fallen * fallen,
    );
  }

  static void _paintCrumb(Canvas canvas, Offset at, double scale) {
    final piece = Rect.fromLTWH(
      at.dx - scale,
      at.dy - scale * 1.4,
      scale * 1.8,
      scale * 1.5,
    );
    canvas
      ..drawRect(piece, Paint()..color = _crumbLit)
      ..drawRect(
        Rect.fromLTRB(
          piece.left,
          piece.bottom - scale * .4,
          piece.right,
          piece.bottom + scale * .1,
        ),
        Paint()..color = _crumbShade,
      );
  }

  /// The dust a treat or a leap raises, and the heart over an empty place.
  void _paintMoments(Canvas canvas, CatRoom room) {
    for (final puff in _life.dust) {
      final at = room.at(puff.spot);
      final paint = Paint()
        ..color = _dust.withValues(alpha: _dustAlpha * (1 - puff.spent));
      for (var k = 0; k < _dustSpecks; k++) {
        final out = (k - (_dustSpecks - 1) / 2) * _dustReach * puff.spent;
        final speck = at.translate(out, -_dustRise * puff.spent);
        canvas.drawRect(
          Rect.fromCenter(
            center: speck,
            width: _speck.width,
            height: _speck.height,
          ),
          paint,
        );
      }
    }
    for (final heart in _life.hearts) {
      final at = room
          .at(heart.spot)
          .translate(0, -_heartStart - _heartRise * heart.spent);
      standPixels(canvas, _heart, at, _heartScale, opacity: 1 - heart.spent);
    }
  }

  void _paintFurniture(Canvas canvas, CatRoom room, Image piece, Offset at) {
    final scale = room.size.height < _lowRoom
        ? _smallFurniture
        : _fullFurniture;
    _paintShadow(canvas, at, _furnitureShadow * scale);
    standPixels(canvas, piece, at, scale);
  }

  /// A shadow reaching [reach] to either side of [at], in rows two high so
  /// it is as coarse as what casts it.
  void _paintShadow(Canvas canvas, Offset at, double reach) {
    const row = 2.0;
    final rows = max(1, (reach * _shadowFlat / row).round());
    final paint = Paint()..color = _shadow;
    for (var k = -rows; k < rows; k++) {
      final out = (k + .5) / rows;
      final half = (reach * sqrt(1 - out * out) / row).round() * row;
      canvas.drawRect(
        Rect.fromLTWH(
          at.dx.roundToDouble() - half,
          at.dy.roundToDouble() + k * row,
          half * 2,
          row,
        ),
        paint,
      );
    }
  }

  @override
  String? memberAt(Offset point, Size size) => _bar.memberAt(point, size.width);

  @override
  void hover(String? id) => _bar.hovered = id;

  @override
  void dispose() {
    _bar.dispose();
    for (final image in [
      _lamp,
      _plant,
      _heart,
      _snore,
      _word,
      _fish,
      ..._yarn,
      ..._mice,
      ..._drawings.values,
      ?_floor,
    ]) {
      image.dispose();
    }
    _drawings.clear();
  }
}

const _heartArt = PixelArt(
  ['.r.r.', 'rrrrr', 'rrrrr', '.rrr.', '..r..'],
  {'r': Color(0xFFFF7D95)},
);

/// "Meow!"
const _wordArt = PixelArt(
  [
    'm...m...............m',
    'mm.mm.mmm.mmm.m...m.m',
    'm.m.m.m.m.m.m.m.m.m.m',
    'm...m.mmm.m.m.m.m.m.m',
    'm...m.m...m.m.m.m.m..',
    'm...m.mmm.mmm..m.m..m',
  ],
  {'m': Color(0xFFF2C94C)},
);

const _fishArt = PixelArt(
  [
    '..dddd...d.',
    '.dbbbbd.dbd',
    'dbebbbbdbbd',
    'dbbbbbbbbbd',
    'dbbbbbbdbbd',
    '.dwwwwd.dbd',
    '..dddd...d.',
  ],
  {
    'b': Color(0xFF8FBFDB),
    'd': Color(0xFF3F6D8C),
    'e': Color(0xFF1C222C),
    'w': Color(0xFFE3F1F8),
  },
);

const _yarnArt = PixelArt(
  ['..rrr..', '.rrlrr.', 'rlrrlrr', 'rrlrrlr', 'rrrlrrr', '.rrrlr.', '..rrr..'],
  {'r': Color(0xFFE0607E), 'l': Color(0xFFFFB3C4)},
);

/// [art], which is square, a quarter of a turn to the right.
PixelArt _turned(PixelArt art) => PixelArt([
  for (var x = 0; x < art.rows.length; x++)
    art.rows.reversed.map((row) => row[x]).join(),
], art.inks);

const _mouseInks = {
  'o': Color(0xFF5B6070),
  'g': Color(0xFFC3C8D4),
  'w': Color(0xFFF1F3F7),
  'e': Color(0xFF1C222C),
  'p': Color(0xFFF2A0A0),
};

/// A mouse facing right, its legs and tail one way and the other.
const _mouseArt = [
  PixelArt([
    '..........oo..',
    '.....ooooogpo.',
    'o...oggggggggo',
    '.o.oggggggeggg',
    '..oogggggggggp',
    '...ogwwwwwwgo.',
    '....oo...oo...',
  ], _mouseInks),
  PixelArt([
    '..........oo..',
    '.....ooooogpo.',
    '.o..oggggggggo',
    'o..oggggggeggo',
    '.ooogggggggggp',
    '...ogwwwwwwgo.',
    '...oo.....oo..',
  ], _mouseInks),
];

const _snoreArt = PixelArt(
  ['zzzz', '..z.', '.z..', 'zzzz'],
  {'z': Color(0xFFE6E9EF)},
);
