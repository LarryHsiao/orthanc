import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_cat_art.dart';
import 'package:orthanc/link_cat_room.dart';

void main() {
  group('the room', () {
    test('keeps a cat at the far end clear of the bar at every height', () {
      const expected = <double>[];

      final hidden = [
        for (var height = 120.0; height <= 300; height++)
          if (CatRoom(Size(800, height)) case final room
              when room.farthest - CatArt.height * room.scale <
                  CatRoom.barHeight)
            height,
      ];

      expect(hidden, expected);
    });

    test('draws the cat at full size where it fits', () {
      const expected = 3.0;

      expect(CatRoom(const Size(800, 200)).scale, expected);
    });

    test('draws the cat smaller in a low pane', () {
      const expected = 2.0;

      expect(CatRoom(const Size(800, 120)).scale, expected);
    });

    test('finds the spot a place on the floor came from', () {
      const expected = Offset(.25, .75);
      final room = CatRoom(const Size(800, 200));

      final spot = room.spotAt(room.at(expected));

      expect(spot.dx, closeTo(expected.dx, 1e-9));
      expect(spot.dy, closeTo(expected.dy, 1e-9));
    });

    test('keeps a point beyond the floor on its edge', () {
      const expected = 1.0;
      final room = CatRoom(const Size(800, 200));

      expect(room.spotAt(const Offset(400, 900)).dy, expected);
    });

    test('has the cat in the middle of a pane too narrow for it', () {
      const expected = 50.0;

      expect(CatRoom(const Size(100, 200)).clear(5), expected);
    });

    test('still has a floor in a pane too low for one', () {
      const expected = Offset(0, CatRoom.barHeight);
      final room = CatRoom(const Size(1, 1));

      final spot = room.spotAt(expected);

      expect(spot.dy, 0);
      expect(room.at(spot).dy, expected.dy);
    });
  });
}
