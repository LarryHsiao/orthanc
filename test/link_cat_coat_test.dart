import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_cat.dart';
import 'package:orthanc/link_cat_coat.dart';
import 'package:orthanc/link_pane.dart';
import 'package:orthanc/link_theme.dart';

void main() {
  test('any coat may be drawn', () {
    final expected = CatCoat.values.toSet();
    final random = Random(1);

    final drawn = {for (var k = 0; k < 100; k++) CatCoat.adopted(random)};

    expect(drawn, expected);
  });

  CatCoat coatOf(int seed) =>
      (linkDisplayFor(LinkTheme.cat, seed: seed)() as CatHome).coat;

  test('each launch may bring a cat of any coat', () {
    final expected = CatCoat.values.toSet();

    final met = {for (var seed = 0; seed < 100; seed++) coatOf(seed)};

    expect(met, expected);
  });

  test('a pane opened again in the same run has the same cat', () {
    const expected = <int>[];

    final changed = [
      for (var seed = 0; seed < 100; seed++)
        if (coatOf(seed) != coatOf(seed)) seed,
    ];

    expect(changed, expected);
  });
}
