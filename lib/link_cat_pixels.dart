import 'dart:typed_data';
import 'dart:ui';

/// Two triangles of three corners, two numbers a corner.
const _cornersPerPixel = 6;
const _numbersPerPixel = _cornersPerPixel * 2;

/// An image of [width] by [height] pixels, each of the colour [colourAt]
/// gives it and clear where it gives none. Whoever asks for it disposes it.
///
/// Drawn rather than decoded, so it is ready within the same frame.
Image bakePixels(
  int width,
  int height,
  Color? Function(int x, int y) colourAt,
) {
  final corners = Float32List(width * height * _numbersPerPixel);
  final colours = Int32List(width * height * _cornersPerPixel);
  var count = 0;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final colour = colourAt(x, y);
      if (colour == null) continue;
      _writeSquare(corners, count * _numbersPerPixel, x, y);
      final first = count * _cornersPerPixel;
      colours.fillRange(first, first + _cornersPerPixel, colour.toARGB32());
      count++;
    }
  }
  return _rasterize(
    width,
    height,
    Vertices.raw(
      VertexMode.triangles,
      Float32List.sublistView(corners, 0, count * _numbersPerPixel),
      colors: Int32List.sublistView(colours, 0, count * _cornersPerPixel),
    ),
  );
}

/// Writes the two triangles covering the pixel at [x], [y] into [corners],
/// from [start] on.
void _writeSquare(Float32List corners, int start, int x, int y) {
  final (l, t) = (x.toDouble(), y.toDouble());
  final (r, b) = (l + 1, t + 1);
  corners[start] = l;
  corners[start + 1] = t;
  corners[start + 2] = r;
  corners[start + 3] = t;
  corners[start + 4] = l;
  corners[start + 5] = b;
  corners[start + 6] = r;
  corners[start + 7] = t;
  corners[start + 8] = r;
  corners[start + 9] = b;
  corners[start + 10] = l;
  corners[start + 11] = b;
}

Image _rasterize(int width, int height, Vertices vertices) {
  final recorder = PictureRecorder();
  Canvas(recorder).drawVertices(vertices, BlendMode.dst, Paint());
  final picture = recorder.endRecording();
  final image = picture.toImageSync(width, height);
  picture.dispose();
  vertices.dispose();
  return image;
}

/// A small picture written out as rows of letters, each letter an ink. A
/// letter with no ink is clear.
class PixelArt {
  const PixelArt(this.rows, this.inks);

  final List<String> rows;
  final Map<String, Color> inks;

  Image bake() =>
      bakePixels(rows.first.length, rows.length, (x, y) => inks[rows[y][x]]);
}

/// Draws [image] over [target], every pixel of it a crisp block.
void paintPixels(
  Canvas canvas,
  Image image,
  Rect target, {
  double opacity = 1,
}) => canvas.drawImageRect(
  image,
  Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
  target,
  Paint()
    ..filterQuality = FilterQuality.none
    ..color = Color.fromRGBO(0, 0, 0, opacity),
);

/// Stands [image] on [foot], the middle of its lowest row, each pixel
/// [scale] wide; [mirrored] turns it to face the other way.
void standPixels(
  Canvas canvas,
  Image image,
  Offset foot,
  double scale, {
  bool mirrored = false,
  double opacity = 1,
}) {
  final size = Size(image.width * scale, image.height * scale);
  canvas
    ..save()
    ..translate(foot.dx.roundToDouble(), foot.dy.roundToDouble());
  if (mirrored) canvas.scale(-1, 1);
  paintPixels(
    canvas,
    image,
    Offset(-size.width / 2, -size.height) & size,
    opacity: opacity,
  );
  canvas.restore();
}
