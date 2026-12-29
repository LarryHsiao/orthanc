import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'link_display.dart';
import 'link_layout.dart';
import 'program_status.dart';

/// A neural link: each session is a neuron on a ring, wired through its
/// own synapse to one core.
///
/// While a session works, small pulses run steadily in along its wire.
/// Each answer fires a bright signal inward; where it lands the core
/// flashes, and a chord joins its synapse to that of the session that
/// answered before it — a relay of who answered after whom. Chords shine as
/// they are drawn, settle, and fade out after a few minutes, the oldest
/// giving way past [chordCap].
///
/// A blocked neuron's wire turns the blocked colour and rings rise off it;
/// a finished one shines steady, its wire touched with green; an idle one
/// is small and dim; a failed one's wire breaks into flickering dashes.
/// When a session joins or leaves, the others glide round the ring to their
/// new places.
class NeuralLink implements LinkDisplay {
  NeuralLink({Random? random})
    : _random = random ?? Random(),
      _flicker = Random();

  /// The most chords the web keeps; a new one past this pushes out the
  /// oldest.
  static const chordCap = 12;

  /// How long a chord lasts, in seconds, the last [chordFade] of them
  /// fading out.
  static const chordLife = 180.0;
  static const chordFade = 30.0;

  /// The ring's half-width and half-height, as shares of the picture's.
  static const _ringX = .36;
  static const _ringY = .37;

  /// How fast a neuron glides to a new place on the ring, as a share of the
  /// way left per second.
  static const _glideSpeed = 5.0;

  /// How far a synapse may stray from halfway along its wire.
  static const _synapseStrayX = 15.0;
  static const _synapseStrayY = 10.0;

  /// How fast a signal runs, in whole journeys per second.
  static const _signalSpeed = 1.4;

  /// The share of its journey a signal spends reaching its synapse — and
  /// so how far along the wire, from neuron to core, the synapse sits.
  static const _toSynapse = .5;

  /// The core's colour sits halfway between the working cyan and the text,
  /// so it reads as neither one state nor another.
  static const _coreMix = .5;
  static const _flashFade = 1.5;
  static const _activationFade = 1.0;
  static const _chordGrowth = .5;

  /// How long a new chord shines brighter and wider than a settled one.
  static const _chordFreshSeconds = 2.0;

  static const _wireWidth = 1.0;
  static const _chordWidth = .8;
  static const _freshChordWidth = 1.2;
  static const _chordAlpha = .28;
  static const _freshChordAlpha = .5;
  static const _restingWireAlpha = .1;
  static const _coreWireAlpha = .1;
  static const _workingCoreWireAlpha = .22;
  static const _awakeWireAlpha = .4;
  static const _workingWireAlpha = .4;
  static const _blockedWireAlpha = .5;
  static const _blockedWireWidth = 1.3;
  static const _doneWireAlpha = .25;
  static const _brokenWireAlpha = .4;
  static const _brokenWireFlicker = .2;
  static const _dash = 3.0;
  static const _dashGap = 4.0;

  /// The pulses running in along a working wire: how many at once, how
  /// fast, how big and how bright.
  static const _pulses = 3;
  static const _pulseSpeed = .55;
  static const _pulseRadius = 1.4;
  static const _pulseAlpha = .75;

  static const _synapseRadius = 1.5;
  static const _synapseSwell = 2.0;
  static const _synapseAlpha = .3;

  /// How lit a finished session's synapse stays.
  static const _doneSynapseLit = .25;
  static const _signalRadius = 3.5;
  static const _coreRadius = 9.0;
  static const _coreSwell = 7.0;
  static const _coreBreath = 1.5;
  static const _coreBreathSpeed = 1.6;
  static const _neuronRadius = 5.0;
  static const _blockedRadius = 5.5;
  static const _idleRadius = 3.5;
  static const _throb = 1.0;
  static const _throbSpeed = 2.0;
  static const _doneStrength = .95;
  static const _idleStrength = .55;
  static const _flickerChance = .15;
  static const _flickerAlpha = .3;

  static const _ringStart = 6.0;
  static const _ringSpread = 20.0;
  static const _ringSpeed = .8;
  static const _ringAlpha = .7;
  static const _ringWidth = 1.2;

  static const _hoverRing = 13.0;
  static const _hoverAlpha = .4;

  static const _labelWidth = 70.0;
  static const _labelFontSize = 10.0;
  static const _labelGap = 8.0;

  /// A click within this distance of a neuron picks it.
  static const _hitRadius = 22.0;

  final Random _random;

  /// For flicker only, so a repaint never shifts the [_random] sequence
  /// that places synapses.
  final Random _flicker;
  final _neurons = <String, _Neuron>{};
  final _signals = <_Signal>[];
  final _chords = <_Chord>[];
  final _brush = Paint();
  String? _hovered;

  /// The session whose answer last reached the core, which the next one's
  /// chord runs from.
  String? _lastLanded;
  double _clock = 0;
  double _flash = 0;

  @visibleForTesting
  int get signalCount => _signals.length;

  @visibleForTesting
  int get chordCount => _chords.length;

  /// The chords, oldest first, each as the two sessions it joins.
  @visibleForTesting
  List<(String, String)> get chords => [for (final c in _chords) (c.a, c.b)];

  @visibleForTesting
  double get coreFlash => _flash;

  /// How far each chord has faded in, oldest first.
  @visibleForTesting
  List<double> get chordGrowth => [for (final c in _chords) c.grown];

  /// How awake session [id]'s synapse is, from 0 to 1.
  @visibleForTesting
  double activation(String id) => _neurons[id]!.activation;

  /// Where session [id]'s neuron is drawn in a picture of [size] — on its
  /// way to its place on the ring, if it is still gliding there.
  @visibleForTesting
  Offset neuronOf(String id, Size size) => _scaled(_neurons[id]!.at!, size);

  /// Where the [index]th of [count] neurons sits in a picture of [size]:
  /// around an ellipse, the first at the top.
  static Offset neuronAt(int index, int count, Size size) =>
      _scaled(_ringPlace(index, count), size);

  /// The [index]th of [count] places round the ring, as shares of the
  /// picture's width and height.
  static Offset _ringPlace(int index, int count) {
    final angle = -pi / 2 + index * 2 * pi / count;
    return Offset(.5 + cos(angle) * _ringX, .5 + sin(angle) * _ringY);
  }

  static Offset _scaled(Offset share, Size size) =>
      Offset(share.dx * size.width, share.dy * size.height);

  @override
  void sync(List<LinkMember> members) {
    final kept = Map.of(_neurons);
    _neurons.clear();
    for (final member in members) {
      _neurons[member.id] = (kept.remove(member.id) ?? _newNeuron())
        ..member = member;
    }
    for (final gone in kept.values) {
      gone.label.dispose();
    }
    // A newcomer starts at its place; the rest glide to theirs.
    for (final (index, neuron) in _neurons.values.indexed) {
      neuron.at ??= _ringPlace(index, _neurons.length);
    }
    _signals.removeWhere((s) => !_neurons.containsKey(s.from));
    _chords.removeWhere(
      (c) => !_neurons.containsKey(c.a) || !_neurons.containsKey(c.b),
    );
    if (!_neurons.containsKey(_lastLanded)) _lastLanded = null;
  }

  _Neuron _newNeuron() => _Neuron(
    Offset(
      (_random.nextDouble() - .5) * 2 * _synapseStrayX,
      (_random.nextDouble() - .5) * 2 * _synapseStrayY,
    ),
    _random.nextDouble() * 2 * pi,
  );

  @override
  void hover(String? id) => _hovered = id;

  @override
  void answer(String id, {Duration took = Duration.zero}) {
    if (_neurons.containsKey(id)) _signals.add(_Signal(id));
  }

  @override
  void advance(Duration elapsed) {
    final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    _clock += seconds;
    _flash = max(0, _flash - seconds * _flashFade);
    final glide = min(1.0, seconds * _glideSpeed);
    for (final (index, neuron) in _neurons.values.indexed) {
      neuron
        ..activation = max(0, neuron.activation - seconds * _activationFade)
        ..at = Offset.lerp(
          neuron.at,
          _ringPlace(index, _neurons.length),
          glide,
        );
    }
    for (final chord in _chords) {
      chord
        ..grown = min(1, chord.grown + seconds * _chordGrowth)
        ..age += seconds;
    }
    _chords.removeWhere((c) => c.age >= chordLife);
    final landed = <String>[];
    for (final signal in _signals) {
      final before = signal.travelled;
      signal.travelled += seconds * _signalSpeed;
      final crossed = before < _toSynapse && signal.travelled >= _toSynapse;
      if (crossed) _neurons[signal.from]!.activation = 1;
      if (signal.travelled >= 1) landed.add(signal.from);
    }
    _signals.removeWhere((s) => s.travelled >= 1);
    landed.forEach(_land);
  }

  /// [id]'s signal reaches the core: it flashes, and a chord joins [id] to
  /// the session that landed before it.
  void _land(String id) {
    _flash = 1;
    final previous = _lastLanded;
    _lastLanded = id;
    if (previous == null || previous == id) return;
    _chords.add(_Chord(previous, id));
    if (_chords.length > chordCap) _chords.removeAt(0);
  }

  @override
  void paint(Canvas canvas, Size size, LinkPalette palette) {
    canvas.drawRect(Offset.zero & size, _paint(palette.background));
    final places = _placesIn(size);
    final core = size.center(Offset.zero);
    _paintChords(canvas, places, palette);
    for (final neuron in _neurons.values) {
      _paintWires(canvas, neuron, places[neuron.member.id]!, core, palette);
    }
    _paintSignals(canvas, places, core, palette);
    final breath = sin(_clock * _coreBreathSpeed) * _coreBreath;
    _glow(
      canvas,
      core,
      _coreRadius + _flash * _coreSwell + breath,
      _coreColor(palette),
    );
    for (final neuron in _neurons.values) {
      _paintNeuron(canvas, neuron, places[neuron.member.id]!, palette);
    }
  }

  /// Each neuron's place and its synapse's, by session id.
  Map<String, _Place> _placesIn(Size size) {
    final core = size.center(Offset.zero);
    return {
      for (final MapEntry(key: id, value: neuron) in _neurons.entries)
        id: () {
          final at = _scaled(neuron.at!, size);
          return _Place(
            at,
            Offset.lerp(at, core, _toSynapse)! + neuron.stray,
            lowerHalf: at.dy >= core.dy,
          );
        }(),
    };
  }

  /// The core's colour — see [_coreMix].
  static Color _coreColor(LinkPalette palette) =>
      Color.lerp(palette.working, palette.foreground, _coreMix)!;

  Paint _paint(Color color, {double width = _wireWidth}) => _brush
    ..color = color
    ..strokeWidth = width
    ..style = PaintingStyle.fill
    ..shader = null;

  /// Each chord, brighter while new and fading at the end of its life.
  void _paintChords(
    Canvas canvas,
    Map<String, _Place> places,
    LinkPalette palette,
  ) {
    final color = _coreColor(palette);
    for (final chord in _chords) {
      final fresh = max(0.0, 1 - chord.age / _chordFreshSeconds);
      final ending = ((chordLife - chord.age) / chordFade).clamp(0.0, 1.0);
      canvas.drawLine(
        places[chord.a]!.synapse,
        places[chord.b]!.synapse,
        _paint(
          color.withValues(
            alpha:
                (_chordAlpha + _freshChordAlpha * fresh) * chord.grown * ending,
          ),
          width: _chordWidth + _freshChordWidth * fresh,
        ),
      );
    }
  }

  /// The wire from a neuron to its synapse — in its state's colour, broken
  /// while failed — and on from the synapse to the core, pulses running
  /// along both while it works.
  void _paintWires(
    Canvas canvas,
    _Neuron neuron,
    _Place place,
    Offset core,
    LinkPalette palette,
  ) {
    final awake = neuron.activation * _awakeWireAlpha;
    final state = neuron.member.state;
    switch (state) {
      case ProgramState.error:
        final flicker = _flicker.nextDouble() * _brokenWireFlicker;
        final color = palette.error.withValues(
          alpha: _brokenWireAlpha + flicker,
        );
        _dashed(canvas, place.neuron, place.synapse, _paint(color));
      case ProgramState.working:
        final color = palette.working.withValues(alpha: _workingWireAlpha);
        canvas.drawLine(place.neuron, place.synapse, _paint(color));
      case ProgramState.blocked:
        final color = palette.blocked.withValues(alpha: _blockedWireAlpha);
        canvas.drawLine(
          place.neuron,
          place.synapse,
          _paint(color, width: _blockedWireWidth),
        );
      case ProgramState.done:
        final color = palette.done.withValues(alpha: _doneWireAlpha + awake);
        canvas.drawLine(place.neuron, place.synapse, _paint(color));
      case ProgramState.idle:
        final color = palette.idle.withValues(alpha: _restingWireAlpha + awake);
        canvas.drawLine(place.neuron, place.synapse, _paint(color));
    }
    final working = state == ProgramState.working;
    final toCore = working
        ? palette.working.withValues(alpha: _workingCoreWireAlpha + awake)
        : palette.idle.withValues(alpha: _coreWireAlpha + awake);
    canvas.drawLine(place.synapse, core, _paint(toCore));
    if (working) _paintPulses(canvas, neuron, place, core, palette);
    _paintSynapse(canvas, neuron, place, palette);
  }

  /// Small pulses running steadily in from a working neuron to the core.
  void _paintPulses(
    Canvas canvas,
    _Neuron neuron,
    _Place place,
    Offset core,
    LinkPalette palette,
  ) {
    for (var k = 0; k < _pulses; k++) {
      final t = (_clock * _pulseSpeed + neuron.phase + k / _pulses) % 1;
      canvas.drawCircle(
        _along(place, core, t),
        _pulseRadius,
        _paint(palette.working.withValues(alpha: _pulseAlpha * (1 - t / 2))),
      );
    }
  }

  /// The point [t] of the way from a neuron, through its synapse, to the
  /// core.
  static Offset _along(_Place place, Offset core, double t) => t < _toSynapse
      ? Offset.lerp(place.neuron, place.synapse, t / _toSynapse)!
      : Offset.lerp(place.synapse, core, (t - _toSynapse) / (1 - _toSynapse))!;

  /// The synapse itself, swelling and brightening while awake, and kept
  /// faintly lit in green once its session is done.
  void _paintSynapse(
    Canvas canvas,
    _Neuron neuron,
    _Place place,
    LinkPalette palette,
  ) {
    final done = neuron.member.state == ProgramState.done;
    final lit = max(neuron.activation, done ? _doneSynapseLit : 0.0);
    canvas.drawCircle(
      place.synapse,
      _synapseRadius + neuron.activation * _synapseSwell,
      _paint(
        (done ? palette.done : palette.foreground).withValues(
          alpha: _synapseAlpha + lit * (1 - _synapseAlpha),
        ),
      ),
    );
  }

  static void _dashed(Canvas canvas, Offset from, Offset to, Paint paint) {
    final length = (to - from).distance;
    if (length == 0) return;
    final step = (to - from) / length;
    for (var d = 0.0; d < length; d += _dash + _dashGap) {
      canvas.drawLine(
        from + step * d,
        from + step * min(d + _dash, length),
        paint,
      );
    }
  }

  void _paintSignals(
    Canvas canvas,
    Map<String, _Place> places,
    Offset core,
    LinkPalette palette,
  ) {
    for (final signal in _signals) {
      _glow(
        canvas,
        _along(places[signal.from]!, core, signal.travelled),
        _signalRadius,
        palette.foreground,
      );
    }
  }

  void _paintNeuron(
    Canvas canvas,
    _Neuron neuron,
    _Place place,
    LinkPalette palette,
  ) {
    final state = neuron.member.state;
    final color = palette.color(state);
    final at = place.neuron;
    switch (state) {
      case ProgramState.working:
        _glow(
          canvas,
          at,
          _neuronRadius + _throb * sin(_clock * _throbSpeed + neuron.phase),
          color,
        );
      case ProgramState.blocked:
        _paintCalling(canvas, neuron, at, color);
        _glow(canvas, at, _blockedRadius, color);
      case ProgramState.done:
        _glow(canvas, at, _neuronRadius, color, strength: _doneStrength);
      case ProgramState.idle:
        _glow(canvas, at, _idleRadius, color, strength: _idleStrength);
      case ProgramState.error:
        final dim = _flicker.nextDouble() < _flickerChance;
        _glow(
          canvas,
          at,
          _neuronRadius,
          color,
          strength: dim ? _flickerAlpha : 1,
        );
    }
    if (neuron.member.id == _hovered) {
      canvas.drawCircle(
        at,
        _hoverRing,
        _paint(palette.foreground.withValues(alpha: _hoverAlpha))
          ..style = PaintingStyle.stroke,
      );
    }
    _paintLabel(canvas, neuron, place, palette);
  }

  /// Rings rising off a blocked neuron: it is calling for its reader.
  void _paintCalling(Canvas canvas, _Neuron neuron, Offset at, Color color) {
    final k = (_clock * _ringSpeed + neuron.phase) % 1;
    canvas.drawCircle(
      at,
      _ringStart + k * _ringSpread,
      _paint(color.withValues(alpha: _ringAlpha * (1 - k)), width: _ringWidth)
        ..style = PaintingStyle.stroke,
    );
  }

  /// The name beneath a neuron on the ring's lower half, above it on the
  /// upper — so it never lies across the wires.
  void _paintLabel(
    Canvas canvas,
    _Neuron neuron,
    _Place place,
    LinkPalette palette,
  ) {
    final label = neuron.label.of(
      neuron.member.name,
      linkNameStyle(neuron.member.state, palette, fontSize: _labelFontSize),
      _labelWidth,
    );
    final top = place.lowerHalf
        ? place.neuron.dy + _labelGap
        : place.neuron.dy - _labelGap - label.height;
    label.paint(canvas, Offset(place.neuron.dx - label.width / 2, top));
  }

  void _glow(
    Canvas canvas,
    Offset at,
    double radius,
    Color color, {
    double strength = 1,
  }) => paintGlow(canvas, _brush, at, radius, color, strength: strength);

  /// The neuron nearest [point], if one is within reach of a click.
  @override
  String? memberAt(Offset point, Size size) {
    String? nearest;
    var best = _hitRadius;
    for (final MapEntry(key: id, value: neuron) in _neurons.entries) {
      final distance = (point - _scaled(neuron.at!, size)).distance;
      if (distance <= best) {
        best = distance;
        nearest = id;
      }
    }
    return nearest;
  }

  @override
  void dispose() {
    for (final neuron in _neurons.values) {
      neuron.label.dispose();
    }
    _neurons.clear();
    _signals.clear();
    _chords.clear();
  }
}

/// One session's neuron and its synapse. A buffer: its state is what it is
/// for.
class _Neuron {
  _Neuron(this.stray, this.phase);

  late LinkMember member;

  /// Where it is drawn, as shares of the picture's width and height; null
  /// until it first takes its place on the ring.
  Offset? at;

  /// How far its synapse strays from halfway along the wire.
  final Offset stray;

  /// Where its throb, its pulses and its rings start.
  final double phase;

  /// How awake its synapse is, from 0 to 1 — set by a passing signal.
  double activation = 0;

  final label = LinkLabel();
}

/// A signal running in from session [from]'s neuron.
class _Signal {
  _Signal(this.from);

  final String from;

  /// The share of its journey run, from 0 to 1.
  double travelled = 0;
}

/// A chord from the synapse of session [a], which answered first, to that
/// of session [b], which answered next.
class _Chord {
  _Chord(this.a, this.b);

  final String a;
  final String b;

  /// How far it has faded in, from 0 to 1.
  double grown = 0;

  /// Seconds since it was drawn.
  double age = 0;
}

/// Where one neuron and its synapse are drawn this frame.
class _Place {
  const _Place(this.neuron, this.synapse, {required this.lowerHalf});

  final Offset neuron;
  final Offset synapse;

  /// Whether the neuron sits on the ring's lower half, level with the core
  /// or below it.
  final bool lowerHalf;
}
