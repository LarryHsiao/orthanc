import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_cat_art.dart';
import 'package:orthanc/link_cat_coat.dart';
import 'package:orthanc/link_cat_pixels.dart';

/// Every drawing of a cat in [coat], by what it shows.
Map<String, PixelArt> _drawings(CatCoat coat) => {
  for (final pose in CatPose.values)
    for (final view in pose.moves ? CatView.values : [CatView.side])
      for (var beat = 0; beat < CatArt.beats; beat++)
        '${pose.name} ${view.name} $beat': CatArt.of(pose, beat, view, coat),
};

void main() {
  for (final coat in CatCoat.values) {
    test('the ${coat.name} cat has an ink for all it is drawn with', () {
      const expected = <String>{};

      final missing = {
        for (final art in _drawings(coat).values)
          for (final row in art.rows)
            for (final letter in row.split(''))
              if (letter != '.' && !art.inks.containsKey(letter)) letter,
      };

      expect(missing, expected);
    });
  }

  test('every drawing keeps to the same grid', () {
    const expected = {(CatArt.width, CatArt.height)};

    final sizes = {
      for (final art in _drawings(CatCoat.orange).values)
        for (final row in art.rows) (row.length, art.rows.length),
    };

    expect(sizes, expected);
  });

  test('the cat stands on the floor in every pose but the air of a run', () {
    const expected = {'run'};

    final aloft = {
      for (final MapEntry(key: name, value: art) in _drawings(
        CatCoat.orange,
      ).entries)
        if (art.rows[CatArt.height - 3].split('').every((ink) => ink == '.'))
          name.split(' ').first,
    };

    expect(aloft.difference(expected), isEmpty);
  });

  test('only a calico has patches', () {
    const expected = [CatCoat.calico];

    final patched = [
      for (final coat in CatCoat.values)
        if (CatArt.of(
          CatPose.sit,
          0,
          CatView.side,
          coat,
        ).rows.any((row) => row.contains('c')))
          coat,
    ];

    expect(patched, expected);
  });
}
