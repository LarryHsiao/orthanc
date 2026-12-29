import 'dart:math';
import 'dart:ui' as ui;
import 'dart:ui' show Picture, PictureRecorder;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'link_display.dart';
import 'link_layout.dart';
import 'link_village_art.dart';
import 'link_village_layout.dart';
import 'link_village_life.dart';
import 'link_villager_art.dart';
import 'program_status.dart';

/// [wanted] labels, each in turn stepped down the screen until it meets none
/// placed before it, with [gap] kept between them — so no two ever overlap.
List<Rect> unoverlapped(List<Rect> wanted, {required double gap}) {
  final placed = <Rect>[];
  for (var rect in wanted) {
    for (
      var clash = _clashOf(rect, placed, gap);
      clash != null;
      clash = _clashOf(rect, placed, gap)
    ) {
      rect = rect.shift(Offset(0, clash.bottom + gap - rect.top));
    }
    placed.add(rect);
  }
  return placed;
}

Rect? _clashOf(Rect rect, List<Rect> placed, double gap) {
  final margin = gap / 2;
  for (final other in placed) {
    if (other.inflate(margin).overlaps(rect.inflate(margin))) return other;
  }
  return null;
}

/// A village, seen from above at an angle: each session is a villager
/// working from its trade's building — a smithy, a stall, a mage's tower.
/// A village holds only some trades' buildings: a villager whose trade has
/// none lodges in another's. All who share a building stand side by side at
/// its door.
///
/// The village is rolled from a seed; a session's trade is drawn from its
/// id, so it keeps its trade while it lives.
class Village implements LinkDisplay {
  /// [random] scatters the smith's sparks and picks villagers' rests and
  /// strolls; a test may pass a seeded one.
  Village({required int seed, Random? random})
    : _seed = seed,
      _layout = VillageLayout.roll(seed),
      _sparks = random ?? Random() {
    _routes = VillageRoutes(_layout);
  }

  /// The most goods that pile up at one door.
  static const pileLimit = 7;

  /// Torch and door light, warm against the night.
  static const _torchLight = Color(0xFFFFB050);
  static const _torchStrength = .55;
  static const _doorLightRadius = 16.0;
  static const _doorStrength = .3;

  /// Mist: how many bands, how wide and tall for the pane, where the first
  /// lies and how far apart, how fast they drift in pixels a second.
  static const _fogBands = 3;
  static const _fogWidth = .7;
  static const _fogHeight = .18;
  static const _fogFrom = .3;
  static const _fogSpacing = .22;
  static const _fogSpeed = 6.0;
  static final _fogPaint = Paint()..color = const Color(0x0FB8C4C8);

  /// The share of the way to the corners that stays clear, and the dark
  /// the corners fall to.
  static const _vignetteClear = .45;
  static const _vignetteEdge = Color(0xD0000000);

  /// How long an answer's flash lasts, in seconds.
  static const _flashSeconds = 1.2;
  static const _flashRadius = 10.0;

  /// How much wider a flash's ring grows as it fades, as a share of its
  /// first width.
  static const _flashGrowth = 1.0;

  /// The most time one frame may move villagers on, in seconds: after a
  /// long pause they pick up where they were, not across the village.
  static const _longestStep = 1.0;

  /// A villager's size on screen, whatever the pane's.
  static const villagerRadius = 4.0;

  /// The pane size at which the whole village is drawn at full size; a
  /// narrower or shorter pane draws it smaller, so all of it stays in view.
  static const fullSize = Size(1300, _sceneBottom - _sceneTop);

  /// How far above and below the square's middle the village reaches, in
  /// pixels at full size: from the glow over the mage's crystal, should
  /// the tower stand in the back row, to a name under a villager at the
  /// front street.
  static const _sceneTop = -405.0;
  static const _sceneBottom = 185.0;

  /// How far apart villagers of one house stand, in tiles.
  static const _villagerSpacing = .9;

  /// How far outside a villager a click still finds it.
  static const _hitSlop = 6.0;

  /// A name is ellipsized past this width.
  static const _nameMaxWidth = 90.0;
  static const _nameFontSize = 9.0;

  /// Room around a name on its dark backing, and below the villager's feet.
  static const _namePadding = EdgeInsets.symmetric(horizontal: 3, vertical: 1);
  static const _nameBelowFeet = 4.0;
  static const _nameGap = 1.0;
  static const _nameBacking = Color(0x99000000);

  static const _glyphFontSize = 15.0;
  static const _dozeFontSize = 10.0;
  static const _glyphEdge = Color(0xCC000000);

  /// How far above a villager's head its glyph floats, and how it bobs.
  static const _glyphAbove = 6.0;
  static const _bobRate = 3.0;
  static const _bobHeight = 1.5;
  static const _blockedGlowRadius = 4.0;

  /// A doze's z rises from beside the head and fades as it goes.
  static const _dozeFrom = Offset(5, -16);
  static const _dozeDrift = Offset(5, -10);
  static const _dozeRate = .5;

  /// Spreads villagers' phases, so no two move in step.
  static const _phaseSpread = 997;
  static const _phaseScale = 10.0;

  /// Draw order, in half tiles from a door's row: the building first, a
  /// whole row back, so even the widest house falls behind its villagers;
  /// then its yard; then the villagers at or near home, all at one row
  /// however many share the door.
  static const _buildingRow = -1.0;
  static const _yardRow = -.75;
  static const _villagerRow = .5;

  /// Within this many tiles of its home spot, a villager is drawn at its
  /// door's row: wider than the spread of a crowd at one door.
  static const _nearHome = 3.0;

  final int _seed;
  final VillageLayout _layout;

  /// The linked sessions, in the order the pane lists them.
  final _members = <String, LinkMember>{};

  /// Seconds the picture has run.
  var _clock = 0.0;
  final Random _sparks;

  late final VillageRoutes _routes;

  /// The session the pointer rests on, named whatever its state.
  String? _hovered;

  /// The darkening toward the pane's edges, made once for its size.
  Paint? _vignette;
  Size? _vignetteSize;
  final _walks = <String, VillagerWalk>{};
  final _flashes = <String, double>{};
  final _piles = <VillageTrade, int>{};

  final _names = <String, LinkLabel>{};
  final _glyphs = <ProgramState, LinkLabel>{};
  final _glow = Paint();

  /// The ground, drawn once for the size it was drawn at.
  Picture? _ground;
  Size? _groundSize;

  /// The ground as last drawn, to see whether a frame drew it anew.
  @visibleForTesting
  Picture? get ground => _ground;

  @override
  void sync(List<LinkMember> members) {
    final staying = {for (final m in members) m.id};
    for (final id in [..._names.keys]) {
      if (!staying.contains(id)) _names.remove(id)!.dispose();
    }
    _walks.removeWhere((id, _) => !staying.contains(id));
    if (!staying.contains(_hovered)) _hovered = null;
    _flashes.removeWhere((id, _) => !staying.contains(id));
    _members
      ..clear()
      ..addEntries([for (final m in members) MapEntry(m.id, m)]);
    _rehome();
  }

  /// Each villager's home before its house's door, beside any others of
  /// the same house; a newcomer starts out there.
  void _rehome() {
    for (final MapEntry(key: id, value: home) in _homes().entries) {
      (_walks[id] ??= VillagerWalk(home: home)).moveHome(home);
    }
  }

  @override
  void hover(String? id) => _hovered = id;

  @override
  void answer(String id, {Duration took = Duration.zero}) {
    if (!_members.containsKey(id)) return;
    _flashes[id] = _flashSeconds;
    _piles.update(
      _houseOf(id).trade,
      (count) => min(count + 1, pileLimit),
      ifAbsent: () => 1,
    );
  }

  @override
  void advance(Duration elapsed) {
    final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    _clock += seconds;
    final step = min(seconds, _longestStep);
    for (final MapEntry(key: id, value: walk) in _walks.entries) {
      walk.advance(
        step,
        state: _members[id]!.state,
        trade: tradeOf(_seed, id),
        routes: _routes,
        random: _sparks,
      );
    }
    _flashes
      ..updateAll((_, left) => max(0, left - seconds))
      ..removeWhere((_, left) => left == 0);
  }

  /// How much of session [id]'s answer flash is left, from one to none.
  @visibleForTesting
  double flashOf(String id) => (_flashes[id] ?? 0) / _flashSeconds;

  /// How many goods lie piled at the door of the house [trade] lives in.
  int pileOf(VillageTrade trade) => _piles[_layout.houseOf(trade).trade] ?? 0;

  /// Where session [id]'s villager is, in ground tiles.
  @visibleForTesting
  Offset walkOf(String id) => _walks[id]!.at;

  /// The buildings, by trade, whose doors stand lit: all but those gone dark.
  Set<VillageTrade> get litDoors =>
      {for (final b in _layout.buildings) b.trade}.difference(darkTrades);

  /// The buildings, by trade, that house a failed session and stand dark.
  Set<VillageTrade> get darkTrades => {
    for (final m in _members.values)
      if (m.state == ProgramState.error) _houseOf(m.id).trade,
  };

  /// Where session [id]'s villager stands in a picture of [size].
  @visibleForTesting
  Offset villagerAt(String id, Size size) {
    final view = _View(size);
    return view.toScreen(_villagers()[id]!);
  }

  @override
  String? memberAt(Offset point, Size size) {
    const reach = villagerRadius + _hitSlop;
    final view = _View(size);
    String? nearest;
    var best = reach;
    for (final MapEntry(key: id, value: where) in _villagers().entries) {
      final distance = (view.toScreen(where) - point).distance;
      if (distance <= best) {
        best = distance;
        nearest = id;
      }
    }
    return nearest;
  }

  @override
  void paint(Canvas canvas, Size size, LinkPalette palette) {
    // A collapsed pane has nothing to show, and no scale to show it at.
    if (size.isEmpty) return;
    final view = _View(size);
    // The scene is drawn at full size and stands taller than a short pane:
    // nothing of it may spill onto the bar above or the panes around.
    canvas
      ..clipRect(Offset.zero & size)
      ..drawPicture(_groundFor(size, view))
      ..save()
      ..translate(view.middle.dx, view.middle.dy)
      ..scale(view.scale);
    final villagers = _villagers();
    final dark = darkTrades;
    _paintLights(canvas);
    for (final piece in _pieces()) {
      _paintPiece(canvas, piece, villagers, dark);
    }
    canvas.restore();
    _paintFlashes(canvas, view, palette, villagers);
    _paintGlyphs(canvas, view, palette, villagers);
    _paintNames(canvas, _nameRects(view, palette, villagers), palette);
    _paintFog(canvas, size);
    canvas.drawRect(Offset.zero & size, _vignetteFor(size));
  }

  /// One piece of the village, of whichever kind it is.
  void _paintPiece(
    Canvas canvas,
    Object piece,
    Map<String, Offset> villagers,
    Set<VillageTrade> dark,
  ) {
    switch (piece) {
      case VillageTree tree:
        VillageArt.tree(canvas, tree, _seed);
      case VillageBuilding building:
        _paintBuilding(canvas, building, dark);
      case _Yard(:final building):
        VillageArt.yard(canvas, building);
        VillageArt.pile(canvas, building, pileOf(building.trade));
      case VillageTile torch:
        VillageArt.torch(canvas, torch);
      case _Well():
        VillageArt.well(canvas);
      case String id:
        VillagerArt.paint(
          canvas,
          villagers[id]!,
          trade: tradeOf(_seed, id),
          state: _members[id]!.state,
          clock: _clock,
          phase: _phaseOf(id),
          random: _sparks,
        );
    }
  }

  /// Warm light pooled on the ground: about each torch, flickering, and
  /// before each lit door.
  void _paintLights(Canvas canvas) {
    for (final (k, torch) in _layout.torches.indexed) {
      paintGlow(
        canvas,
        _glow,
        villageTileMiddle(torch),
        VillageArt.torchLight(clock: _clock, torch: k),
        _torchLight,
        strength: _torchStrength,
      );
    }
    final lit = litDoors;
    for (final b in _layout.buildings) {
      if (!lit.contains(b.trade)) continue;
      paintGlow(
        canvas,
        _glow,
        villageTileMiddle(b.door),
        _doorLightRadius,
        _torchLight,
        strength: _doorStrength,
      );
    }
  }

  /// Bands of mist drifting slowly across the pane, wrapping round.
  void _paintFog(Canvas canvas, Size size) {
    for (var k = 0; k < _fogBands; k++) {
      final width = size.width * _fogWidth;
      final travel = size.width + width;
      final x =
          (_clock * _fogSpeed * (k + 1) + k * travel / _fogBands) % travel -
          width / 2;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x, size.height * (_fogFrom + k * _fogSpacing)),
          width: width,
          height: size.height * _fogHeight,
        ),
        _fogPaint,
      );
    }
  }

  Paint _vignetteFor(Size size) {
    if (_vignette case final vignette? when _vignetteSize == size) {
      return vignette;
    }
    _vignetteSize = size;
    _vignette?.shader?.dispose();
    return _vignette = Paint()
      ..shader = ui.Gradient.radial(
        size.center(Offset.zero),
        size.longestSide / 2,
        const [Color(0x00000000), _vignetteEdge],
        const [_vignetteClear, 1],
      );
  }

  /// [building], dark and smoking hard when it houses a failed
  /// session, else lit with a thin wisp from its chimney.
  void _paintBuilding(
    Canvas canvas,
    VillageBuilding building,
    Set<VillageTrade> dark,
  ) {
    final failed = dark.contains(building.trade);
    VillageArt.building(canvas, building);
    if (failed) VillageArt.darken(canvas, building);
    VillageArt.smoke(canvas, building, _clock, heavy: failed);
  }

  /// A ring of light round each villager just answered, fading out.
  void _paintFlashes(
    Canvas canvas,
    _View view,
    LinkPalette palette,
    Map<String, Offset> villagers,
  ) {
    for (final MapEntry(key: id, value: left) in _flashes.entries) {
      final share = left / _flashSeconds;
      paintGlow(
        canvas,
        _glow,
        view
            .toScreen(villagers[id]!)
            .translate(0, -VillagerArt.height / 2 * view.scale),
        _flashRadius * (1 + _flashGrowth * (1 - share)),
        palette.done,
        strength: share,
      );
    }
  }

  /// Where each named villager's name stands in a picture of [size]: only
  /// the blocked and the failed are named, and no two names overlap.
  @visibleForTesting
  Map<String, Rect> nameRects(Size size, LinkPalette palette) =>
      _nameRects(_View(size), palette, _villagers());

  Map<String, Rect> _nameRects(
    _View view,
    LinkPalette palette,
    Map<String, Offset> villagers,
  ) {
    final named = [
      for (final MapEntry(key: id, value: member) in _members.entries)
        if (member.state == ProgramState.blocked ||
            member.state == ProgramState.error ||
            id == _hovered)
          id,
    ];
    final wanted = [
      for (final id in named)
        _nameRectAt(view.toScreen(villagers[id]!), _nameOf(id, palette).size),
    ];
    final placed = unoverlapped(wanted, gap: _nameGap);
    return {for (final (i, id) in named.indexed) id: placed[i]};
  }

  /// The backing for a name of [text]'s size under [feet]: centred on the
  /// text, then lowered by half the padding, so the backing's top lies
  /// [_nameBelowFeet] below the feet.
  Rect _nameRectAt(Offset feet, Size text) => Rect.fromCenter(
    center: feet.translate(0, _nameBelowFeet + text.height / 2),
    width: text.width + _namePadding.horizontal,
    height: text.height + _namePadding.vertical,
  ).shift(Offset(0, _namePadding.vertical / 2));

  TextPainter _nameOf(String id, LinkPalette palette) {
    final member = _members[id]!;
    return _names
        .putIfAbsent(id, LinkLabel.new)
        .of(
          member.name,
          linkNameStyle(member.state, palette, fontSize: _nameFontSize),
          _nameMaxWidth,
        );
  }

  void _paintNames(
    Canvas canvas,
    Map<String, Rect> rects,
    LinkPalette palette,
  ) {
    final backing = Paint()..color = _nameBacking;
    for (final MapEntry(key: id, value: rect) in rects.entries) {
      canvas.drawRect(rect, backing);
      _nameOf(id, palette).paint(canvas, rect.topLeft + _namePadding.topLeft);
    }
  }

  /// A gold ? over each blocked villager in its own pool of light, a red !
  /// over each failed one, and a z rising from each dozing one.
  void _paintGlyphs(
    Canvas canvas,
    _View view,
    LinkPalette palette,
    Map<String, Offset> villagers,
  ) {
    for (final MapEntry(key: id, value: feet) in villagers.entries) {
      final state = _members[id]!.state;
      final phase = _phaseOf(id);
      if (state == ProgramState.idle) {
        _paintDoze(canvas, view.toScreen(feet), phase, palette);
        continue;
      }
      if (state != ProgramState.blocked && state != ProgramState.error) {
        continue;
      }
      final bob = sin(_clock * _bobRate + phase) * _bobHeight;
      final over = view
          .toScreen(feet.translate(0, -VillagerArt.height))
          .translate(0, -_glyphAbove + bob);
      if (state == ProgramState.blocked) {
        paintGlow(canvas, _glow, over, _blockedGlowRadius, palette.blocked);
      }
      _paintCentred(canvas, _glyphOf(state, palette), over);
    }
  }

  void _paintDoze(Canvas canvas, Offset feet, double phase, LinkPalette p) {
    final k = (_clock * _dozeRate + phase) % 1;
    final at = feet + _dozeFrom + _dozeDrift * k;
    final glyph = _glyphOf(ProgramState.idle, p);
    canvas.saveLayer(
      Rect.fromCenter(
        center: at,
        width: glyph.width * 2,
        height: glyph.height * 2,
      ),
      Paint()..color = Color.fromRGBO(0, 0, 0, 1 - k),
    );
    _paintCentred(canvas, glyph, at);
    canvas.restore();
  }

  static void _paintCentred(Canvas canvas, TextPainter text, Offset at) =>
      text.paint(canvas, at - Offset(text.width / 2, text.height / 2));

  TextPainter _glyphOf(ProgramState state, LinkPalette palette) {
    const edge = [Shadow(color: _glyphEdge, blurRadius: 2)];
    final (text, style) = switch (state) {
      ProgramState.blocked => (
        '?',
        TextStyle(
          fontSize: _glyphFontSize,
          fontWeight: FontWeight.w900,
          color: palette.blocked,
          shadows: edge,
        ),
      ),
      ProgramState.error => (
        '!',
        TextStyle(
          fontSize: _glyphFontSize,
          fontWeight: FontWeight.w900,
          color: palette.error,
          shadows: edge,
        ),
      ),
      _ => (
        'z',
        TextStyle(
          fontSize: _dozeFontSize,
          fontStyle: FontStyle.italic,
          color: palette.foreground,
        ),
      ),
    };
    return _glyphs
        .putIfAbsent(state, LinkLabel.new)
        .of(text, style, double.infinity);
  }

  /// Villager [id]'s own offset into the picture's clock.
  static double _phaseOf(String id) =>
      id.codeUnits.fold(0, (sum, unit) => (sum * 31 + unit) % _phaseSpread) /
      _phaseSpread *
      _phaseScale;

  @override
  void dispose() {
    for (final label in [..._names.values, ..._glyphs.values]) {
      label.dispose();
    }
    _names.clear();
    _glyphs.clear();
    _members.clear();
    _walks.clear();
    _flashes.clear();
    _piles.clear();
    _ground?.dispose();
    _ground = null;
    _vignette?.shader?.dispose();
    _vignette = null;
  }

  Picture _groundFor(Size size, _View view) {
    if (_ground case final ground? when _groundSize == size) return ground;
    _ground?.dispose();
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder)
      ..translate(view.middle.dx, view.middle.dy)
      ..scale(view.scale);
    final scene = Rect.fromPoints(
      view.toScene(Offset.zero),
      view.toScene(size.bottomRight(Offset.zero)),
    );
    VillageArt.ground(canvas, _layout, _seed, scene);
    _groundSize = size;
    return _ground = recorder.endRecording();
  }

  /// Everything standing on the ground, in the order it is drawn.
  @visibleForTesting
  List<Object> get drawOrder => _pieces();

  /// Everything standing on the ground, back to front, so nearer pieces
  /// are drawn over farther ones.
  List<Object> _pieces() {
    final pieces = <(double, Object)>[
      for (final tree in _layout.trees) (tree.tile.down * 1.0, tree),
      for (final b in _layout.buildings) ...[
        (b.door.down + _buildingRow, b),
        (b.door.down + _yardRow, _Yard(b)),
      ],
      for (final torch in _layout.torches) (torch.down * 1.0, torch),
      (0, const _Well()),
      for (final id in _members.keys) (_rowOf(id), id),
    ];
    // Pieces in one row keep the order they were listed in — a building
    // before the torch at its door — since a plain sort would not.
    final order = [...pieces.indexed]
      ..sort((a, b) {
        final byRow = a.$2.$1.compareTo(b.$2.$1);
        return byRow != 0 ? byRow : a.$1.compareTo(b.$1);
      });
    return [for (final (_, (_, piece)) in order) piece];
  }

  /// The draw row of session [id]'s villager: by its door's row while it
  /// is at or near home, however far along the door it stands; else by
  /// where it walks, half tiles down the screen.
  double _rowOf(String id) {
    final walk = _walks[id]!;
    final door = _houseOf(id).door;
    if ((walk.at - walk.home).distance < _nearHome) {
      return door.down + _villagerRow;
    }
    final at = walk.at;
    return at.dx + at.dy - 2 * VillageLayout.centre - 1 + _villagerRow;
  }

  /// The building session [id]'s villager lives in.
  VillageBuilding _houseOf(String id) => _layout.houseOf(tradeOf(_seed, id));

  /// Where each villager is now, at full size around the square's middle.
  Map<String, Offset> _villagers() => {
    for (final MapEntry(key: id, value: walk) in _walks.entries)
      id: villageIso(walk.at.dx, walk.at.dy),
  };

  /// Each villager's home, in ground tiles: its house's door, side by side
  /// with any others of the same house.
  Map<String, Offset> _homes() {
    final groups = <VillageBuilding, List<String>>{};
    for (final id in _members.keys) {
      groups.putIfAbsent(_houseOf(id), () => []).add(id);
    }
    return {
      for (final MapEntry(key: house, value: ids) in groups.entries)
        for (final (k, id) in ids.indexed)
          id: Offset(
            house.door.x +
                _half +
                (k - (ids.length - 1) / 2) * _villagerSpacing,
            house.door.y + _half,
          ),
    };
  }

  static const _half = .5;
}

/// The yard before a building's door, drawn in its own row.
class _Yard {
  const _Yard(this.building);

  final VillageBuilding building;
}

/// The well at the square's middle.
class _Well {
  const _Well();
}

/// How the scene — drawn at full size around the square's middle — lands
/// in a picture of one size: centred in it, and drawn smaller wherever the
/// picture is narrower or shorter than [Village.fullSize].
class _View {
  _View(Size size) : this._(size, _scaleFor(size));

  _View._(Size size, this.scale)
    : middle = Offset(
        size.width / 2,
        size.height / 2 -
            (Village._sceneTop + Village._sceneBottom) / 2 * scale,
      );

  static double _scaleFor(Size size) => [
    size.width / Village.fullSize.width,
    size.height / Village.fullSize.height,
    1.0,
  ].reduce(min);

  final double scale;
  final Offset middle;

  Offset toScreen(Offset scene) => middle + scene * scale;

  Offset toScene(Offset screen) => (screen - middle) / scale;
}
