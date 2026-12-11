import 'dart:ui';

/// A paint that fills with [colour].
Paint fill(Color colour) => Paint()..color = colour;

/// A paint that strokes [width] wide in [colour].
Paint stroke(Color colour, double width) => Paint()
  ..color = colour
  ..strokeWidth = width
  ..style = PaintingStyle.stroke;

/// The closed shape through [points].
Path polygon(List<Offset> points) => Path()..addPolygon(points, true);
