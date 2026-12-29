import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_cat_pixels.dart';

void main() {
  test(
    'an image holds each pixel\'s own colour, and none where there is none',
    () async {
      const red = Color(0xFFFF0000);
      const blue = Color(0xFF0000FF);
      const expected = [255, 0, 0, 255, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 255, 255];
      const art = PixelArt(['r.', '.b'], {'r': red, 'b': blue});

      final image = art.bake();
      final bytes = await image.toByteData();

      expect(bytes!.buffer.asUint8List(), expected);
      image.dispose();
    },
  );
}
