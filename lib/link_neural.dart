import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'link_display.dart';
import 'link_layout.dart';
import 'program_status.dart';

/// A neural link: each session is a neuron on a ring, wired through its
/// own synapse to one core. Each answer fires a signal inward; where it
/// lands, the core flashes and a faint chord joins two synapses, so the
/// web thickens as the answers come.
class NeuralLink implements LinkDisplay {
  NeuralLink({Random? random})
    : _random = random ?? Random(),
      _flicker = Random();

  /// The most chords the web keeps.
  static const chordCap = 50;

  /// The ring's half-width and half-height, as shares of the picture's.
  static const _ringX = .36;
  static const _ringY = .37;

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

  static const _wireWidth = 1.0;
  static const _chordWidth = .7;
  static const _chordAlpha = .14;
  static const _restingWireAlpha = .12;
  static const _coreWireAlpha = .1;
  static const _awakeWireAlpha = .4;
  static const _workingWireAlpha = .3;
  static const _brokenWireAlpha = .4;
  static const _brokenWireFlicker = .2;
  static const _dash = 3.0;
  static const _dashGap = 4.0;

  static const _synapseRadius = 1.5;
  static const _synapseSwell = 2.0;
  static const _synapseAlpha = .3;
  static const _signalRadius = 2.5;
  static const _coreRadius = 9.0;
  static const _coreSwell = 6.0;
  static const _coreBreath = 1.5;
  static const _coreBreathSpeed = 1.6;
  static const _neuronRadius = 5.0;
  static const _throb = 1.5;
  static const _throbSpeed = 5.0;
  static const _restingGlowAlpha = .55;
  static const _flickerChance = .15;
  static const _flickerAlpha = .3;

  static const _ringStart = 6.0;
  static const _ringSpread = 18.0;
  static const _ringSpeed = .7;
  static const _ringAlpha = .6;

  static const _labelWidth = 70.0;
  static const _labelFontSize = 10.0;
  static const _labelGap = 8.0;

  /// A click within this distance of a neuron picks it.
  static const _hitRadius = 22.0;

  final Random _random;

  /// For flicker only, so a repaint never shifts the [_random] sequence
  /// that places synapses and picks chords.
  final Random _flicker;
  final _neurons = <String, _Neuron>{};
  final _signals = <_Signal>[];
  final _chords = <_Chord>[];
  final _brush = Paint();
  double _clock = 0;
  double _flash = 0;

  @visibleForTesting
  int get signalCount => _signals.length;

  @visibleForTesting
  int get chordCount => _chords.length;

  @visibleForTesting
  double get coreFlash => _flash;

  /// How far each chord has faded in, oldest first.
  @visibleForTesting
  List<double> get chordGrowth => [for (final c in _chords) c.grown];

  /// How awake session [id]'s synapse is, from 0 to 1.
  @visibleForTesting
  double activation(String id) => _neurons[id]!.activation;

  /// Where the [index]th of [count] neurons sits in a picture of [size]:
  /// around an ellipse, the first at the top.
  static Offset neuronAt(int index, int count, Size size) {
    final angle = -pi / 2 + index * 2 * pi / count;
    final center = size.center(Offset.zero);
    return center +
        Offset(
          cos(angle) * size.width * _ringX,
          sin(angle) * size.height * _ringY,
        );
  }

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
    _signals.removeWhere((s) => !_neurons.containsKey(s.from));
    _chords.removeWhere(
      (c) => !_neurons.containsKey(c.a) || !_neurons.containsKey(c.b),
    );
  }

  _Neuron _newNeuron() => _Neuron(
    Offset(
      (_random.nextDouble() - .5) * 2 * _synapseStrayX,
      (_random.nextDouble() - .5) * 2 * _synapseStrayY,
    ),
  );

  @override
  void hover(String? id) {}

  @override
  void answer(String id) {
    if (_neurons.containsKey(id)) _signals.add(_Signal(id));
  }

  @override
  void advance(Duration elapsed) {
    final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    _clock += seconds;
    _flash = max(0, _flash - seconds * _flashFade);
    for (final neuron in _neurons.values) {
      neuron.activation = max(0, neuron.activation - seconds * _activationFade);
    }
    for (final chord in _chords) {
      chord.grown = min(1, chord.grown + seconds * _chordGrowth);
    }
    var arrived = 0;
    for (final signal in _signals) {
      final before = signal.travelled;
      signal.travelled += seconds * _signalSpeed;
      final crossed = before < _toSynapse && signal.travelled >= _toSynapse;
      if (crossed) _neurons[signal.from]!.activation = 1;
      if (signal.travelled >= 1) arrived++;
    }
    _signals.removeWhere((s) => s.travelled >= 1);
    for (var k = 0; k < arrived; k++) {
      _land();
    }
  }

  /// A signal reaches the core: it flashes, and two synapses are joined.
  void _land() {
    _flash = 1;
    if (_chords.length >= chordCap || _neurons.length < 2) return;
    final ids = _neurons.keys.toList();
    final a = _random.nextInt(ids.length);
    // Drawn from the others, so the two ends always differ.
    var b = _random.nextInt(ids.length - 1);
    if (b >= a) b++;
    _chords.add(_Chord(ids[a], ids[b]));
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
    final places = <String, _Place>{};
    var index = 0;
    for (final MapEntry(key: id, value: neuron) in _neurons.entries) {
      final at = neuronAt(index, _neurons.length, size);
      places[id] = _Place(
        index++,
        at,
        Offset.lerp(at, core, _toSynapse)! + neuron.stray,
        lowerHalf: at.dy >= core.dy,
      );
    }
    return places;
  }

  /// The core's colour — see [_coreMix].
  static Color _coreColor(LinkPalette palette) =>
      Color.lerp(palette.working, palette.foreground, _coreMix)!;

  Paint _paint(Color color, {double width = _wireWidth}) => _brush
    ..color = color
    ..strokeWidth = width
    ..style = PaintingStyle.fill
    ..shader = null;

  void _paintChords(
    Canvas canvas,
    Map<String, _Place> places,
    LinkPalette palette,
  ) {
    for (final chord in _chords) {
      canvas.drawLine(
        places[chord.a]!.synapse,
        places[chord.b]!.synapse,
        _paint(
          _coreColor(palette).withValues(alpha: _chordAlpha * chord.grown),
          width: _chordWidth,
        ),
      );
    }
  }

  /// The wire from a neuron to its synapse — bright while working, broken
  /// while failed — and on from the synapse to the core.
  void _paintWires(
    Canvas canvas,
    _Neuron neuron,
    _Place place,
    Offset core,
    LinkPalette palette,
  ) {
    final awake = neuron.activation * _awakeWireAlpha;
    switch (neuron.member.state) {
      case ProgramState.error:
        final flicker = _flicker.nextDouble() * _brokenWireFlicker;
        final color = palette.error.withValues(
          alpha: _brokenWireAlpha + flicker,
        );
        _dashed(canvas, place.neuron, place.synapse, _paint(color));
      case ProgramState.working:
        final color = palette.working.withValues(alpha: _workingWireAlpha);
        canvas.drawLine(place.neuron, place.synapse, _paint(color));
      case ProgramState.idle || ProgramState.blocked || ProgramState.done:
        final color = palette.idle.withValues(alpha: _restingWireAlpha + awake);
        canvas.drawLine(place.neuron, place.synapse, _paint(color));
    }
    final toCore = palette.idle.withValues(alpha: _coreWireAlpha + awake);
    canvas.drawLine(place.synapse, core, _paint(toCore));
    _paintSynapse(canvas, neuron, place, palette);
  }

  /// The synapse itself, swelling and brightening while awake.
  void _paintSynapse(
    Canvas canvas,
    _Neuron neuron,
    _Place place,
    LinkPalette palette,
  ) {
    canvas.drawCircle(
      place.synapse,
      _synapseRadius + neuron.activation * _synapseSwell,
      _paint(
        palette.foreground.withValues(
          alpha: _synapseAlpha + neuron.activation * (1 - _synapseAlpha),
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
      final place = places[signal.from]!;
      final t = signal.travelled;
      final at = t < _toSynapse
          ? Offset.lerp(place.neuron, place.synapse, t / _toSynapse)!
          : Offset.lerp(
              place.synapse,
              core,
              (t - _toSynapse) / (1 - _toSynapse),
            )!;
      _glow(canvas, at, _signalRadius, palette.working);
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
    final radius = state == ProgramState.working
        ? _neuronRadius + _throb * sin(_clock * _throbSpeed + place.index)
        : _neuronRadius;
    final strength = switch (state) {
      ProgramState.done => _restingGlowAlpha,
      ProgramState.error when _flicker.nextDouble() < _flickerChance =>
        _flickerAlpha,
      _ => 1.0,
    };
    _glow(canvas, place.neuron, radius, color, strength: strength);
    if (state == ProgramState.blocked) _paintCalling(canvas, place, color);
    _paintLabel(canvas, neuron, place, palette);
  }

  /// Rings rising off a blocked neuron: it is calling for its reader.
  void _paintCalling(Canvas canvas, _Place place, Color color) {
    final k = (_clock * _ringSpeed + place.index) % 1;
    canvas.drawCircle(
      place.neuron,
      _ringStart + k * _ringSpread,
      _paint(color.withValues(alpha: _ringAlpha * (1 - k)))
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
    var index = 0;
    for (final id in _neurons.keys) {
      final distance =
          (point - neuronAt(index++, _neurons.length, size)).distance;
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
  _Neuron(this.stray);

  late LinkMember member;

  /// How far its synapse strays from halfway along the wire.
  final Offset stray;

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

/// A faint line between the synapses of sessions [a] and [b].
class _Chord {
  _Chord(this.a, this.b);

  final String a;
  final String b;

  /// How far it has faded in, from 0 to 1.
  double grown = 0;
}

/// Where one neuron and its synapse are drawn this frame.
class _Place {
  const _Place(
    this.index,
    this.neuron,
    this.synapse, {
    required this.lowerHalf,
  });

  final int index;
  final Offset neuron;
  final Offset synapse;

  /// Whether the neuron sits on the ring's lower half, level with the core
  /// or below it.
  final bool lowerHalf;
}
