import 'dart:math';
import 'dart:ui';

import 'link_cat_pixels.dart';
import 'link_cat_room.dart';

/// A colour as red, green and blue, each from 0 to 255 and free to run
/// over while light is still being added to it.
typedef _Rgb = (double, double, double);

/// The cat's floor: planks in square blocks, a rug, moonlight fallen
/// through a window out of sight, and a lamp's warm ring.
///
/// Worked out one coarse pixel at a time, so it is baked once for a room
/// and kept.
class CatFloor {
  CatFloor(this._room);

  final CatRoom _room;
  late final Offset _lampAt = lampIn(_room);
  late final (int, int) _rugMiddle = _axes(_room.at(CatRoom.rug));
  late final (int, int) _moonMiddle = _axes(_inRoom(_room, _moonAt));

  /// How many logical pixels each pixel of the floor covers.
  static const cell = 3.0;

  static const _blockWide = 32;
  static const _plankWide = 8;
  static const _seamWide = 3;
  static const _gapWide = 2;
  static const _planks = <_Rgb>[
    (96, 65, 48),
    (101, 69, 51),
    (112, 78, 56),
    (117, 82, 59),
  ];
  static const _Rgb _seam = (70, 46, 38);
  static const _Rgb _gap = (86, 59, 45);

  /// How much of the wood is grain, and how much darker it is.
  static const _grainShare = .1;
  static const _grainShade = 5.0;

  static const _Rgb _rugField = (62, 118, 128);
  static const _Rgb _rugInner = (46, 92, 106);
  static const _Rgb _rugTrim = (212, 192, 150);
  static const _rugHalfLong = 8;
  static const _rugHalfWide = 7;

  /// How far in from the rug's rim its edge, the band inside that and the
  /// thin line round the middle each end.
  static const _rugEdge = 3;
  static const _rugBand = 8;
  static const _rugLine = 10;

  static const _Rgb _moon = (66, 92, 150);
  static const _moonAt = Offset(.2, .5);
  static const _moonReach = 30;
  static const _moonMullion = 2;
  static const _moonTint = .34;
  static const _moonLift = .12;

  static const _Rgb _lamp = (255, 170, 84);
  static const _lampReach = 270.0;
  static const _lampTint = .5;

  /// Bright in the middle and darker towards the sides, never below
  /// [_darkest].
  static const _brightest = 1.02;
  static const _darkest = .36;
  static const _falloff = .95;

  /// The oval of light: how far down the floor its middle is, and how far
  /// it reaches, as shares of the floor.
  static const _lightDown = .56;
  static const _lightWide = .62;
  static const _lightDeep = 1.05;

  /// How far in from its side each piece of furniture stands, and how far
  /// down the floor.
  static const _lampInset = 22.0;
  static const _lampDown = .7;
  static const _plantInset = 20.0;
  static const _plantDown = .82;

  /// Colours are kept this far apart, and dithered between.
  static const _colourStep = 6;
  static const _dither = [
    [0, 8, 2, 10],
    [12, 4, 14, 6],
    [3, 11, 1, 9],
    [15, 7, 13, 5],
  ];
  static const _ditherLevels = 16;

  Image bake() => bakePixels(
    (_room.size.width / cell).ceil(),
    ((_room.size.height - CatRoom.barHeight) / cell).ceil(),
    _colourAt,
  );

  Color _colourAt(int x, int y) {
    final (r, g, b) = _lit(x, y);
    final nudge = _dither[y % 4][x % 4] / _ditherLevels;
    int stepped(double c) =>
        ((c / _colourStep + nudge).floor() * _colourStep).clamp(0, 255);
    return Color.fromARGB(255, stepped(r), stepped(g), stepped(b));
  }

  /// The colour at column [x] and row [y], with the room's light on it.
  _Rgb _lit(int x, int y) {
    final at = Offset((x + .5) * cell, CatRoom.barHeight + (y + .5) * cell);
    final (along, over) = _axes(at);
    final moonlit = _moonlit(along, over);
    final (r, g, b) = _rugColour(along, over) ?? _woodColour(along, over);
    final shade = _shade(at) * (moonlit ? 1 + _moonLift : 1);
    final moon = moonlit ? _moonTint : 0.0;
    final glow = max(0.0, 1 - CatRoom.apart(at, _lampAt) / _lampReach);
    final lamp = glow * glow * _lampTint;
    return (
      r * shade + _moon.$1 * moon + _lamp.$1 * lamp,
      g * shade + _moon.$2 * moon + _lamp.$2 * lamp,
      b * shade + _moon.$3 * moon + _lamp.$3 * lamp,
    );
  }

  double _shade(Offset at) {
    final Size(:width, :height) = _room.size;
    final deep = max(height - CatRoom.barHeight, 1);
    final out = Offset(
      (at.dx - width / 2) / (width * _lightWide),
      (at.dy - CatRoom.barHeight - deep * _lightDown) / (deep * _lightDeep),
    );
    return max(_darkest, _brightest - out.distanceSquared * _falloff);
  }

  /// [at] along the floor's own two axes, in half cells. They run down to
  /// the right and down to the left, two across for one down.
  static (int, int) _axes(Offset at) {
    final x = (at.dx / cell).floor();
    final y = (at.dy / cell).floor();
    return (x + 2 * y, 2 * y - x);
  }

  /// Square blocks of four planks, each laid crosswise to its neighbours.
  static _Rgb _woodColour(int a, int b) {
    final (blockA, blockB) = (
      (a / _blockWide).floor(),
      (b / _blockWide).floor(),
    );
    if (a % _blockWide < _seamWide || b % _blockWide < _seamWide) return _seam;
    final crosswise = (blockA + blockB).isOdd;
    final (along, over) = crosswise ? (a, b) : (b, a);
    if (over % _plankWide < _gapWide) return _gap;
    final plank = (over / _plankWide).floor();
    final tone = (_noise(blockA * 7 + plank, blockB * 5) * 2).floor();
    final (r, g, blue) = _planks[(crosswise ? 2 : 0) + tone];
    final grain = _noise((along / 6).floor(), (over / 2).floor());
    if (grain <= 1 - _grainShare) return (r, g, blue);
    return (r - _grainShade, g - _grainShade, blue - _grainShade);
  }

  /// A scattering from 0 up to 1 that is the same at every baking.
  static double _noise(int a, int b) {
    final n = sin(a * 127.1 + b * 311.7) * 43758.5453;
    return n - n.floorToDouble();
  }

  /// The rug's colour, or null off the rug.
  _Rgb? _rugColour(int a, int b) {
    final (midA, midB) = _rugMiddle;
    final rim = min(
      _rugHalfLong * _room.scale - (a - midA).abs(),
      _rugHalfWide * _room.scale - (b - midB).abs(),
    );
    if (rim < 0) return null;
    if (rim < _rugEdge) return _rugTrim;
    if (rim < _rugBand) return _rugInner;
    return rim < _rugLine ? _rugTrim : _rugField;
  }

  /// Whether moonlight falls here: four panes of it, along the floor's axes.
  bool _moonlit(int a, int b) {
    final (midA, midB) = _moonMiddle;
    final (offA, offB) = ((a - midA).abs(), (b - midB).abs());
    return max(offA, offB) < _moonReach && min(offA, offB) >= _moonMullion;
  }

  static Offset _inRoom(CatRoom room, Offset share) => Offset(
    room.size.width * share.dx,
    CatRoom.barHeight + (room.size.height - CatRoom.barHeight) * share.dy,
  );

  /// Where the lamp stands, by the right-hand side.
  static Offset lampIn(CatRoom room) => Offset(
    room.size.width - _lampInset,
    _inRoom(room, const Offset(0, _lampDown)).dy,
  );

  /// Where the plant stands, by the left-hand side.
  static Offset plantIn(CatRoom room) =>
      Offset(_plantInset, _inRoom(room, const Offset(0, _plantDown)).dy);
}

/// The standing lamp.
const catLampArt = PixelArt(
  [
    '...ssssss...',
    '..sllllls...',
    '..sllllllss.',
    '.sslllllllss',
    '.slllllllls.',
    'sslllllllls.',
    'ssssssssssss',
    '.....p......',
    '.....p......',
    '.....p......',
    '.....p......',
    '.....p......',
    '.....p......',
    '.....p......',
    '.....p......',
    '.....p......',
    '.....p......',
    '.....p......',
    '...ppppp....',
    '..ppppppp...',
  ],
  {'s': Color(0xFFE0913F), 'l': Color(0xFFFFE2A6), 'p': Color(0xFF8A7088)},
);

/// The potted plant.
const catPlantArt = PixelArt(
  [
    '.....g...g..',
    '.g...gg.gg..',
    '.gg..hg.g...',
    '..hg.hgg..g.',
    '..ghghg.ggg.',
    'g..hghggh...',
    'ggghhghh....',
    '..gghhg.....',
    '....hh......',
    '..tttttttt..',
    '..kkkkkkkk..',
    '..tttttttt..',
    '...tttttt...',
    '...tttttt...',
    '....tttt....',
  ],
  {
    'g': Color(0xFF4F9A63),
    'h': Color(0xFF33704A),
    't': Color(0xFFB5694A),
    'k': Color(0xFF8E4C35),
  },
);
