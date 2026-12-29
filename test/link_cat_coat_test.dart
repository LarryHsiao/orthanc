import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_cat_coat.dart';
import 'package:orthanc/link_pane.dart';
import 'package:orthanc/link_theme.dart';
import 'package:orthanc/settings.dart';

void main() {
  test('any coat may be drawn', () {
    final expected = CatCoat.values.toSet();
    final random = Random(1);

    final drawn = {for (var k = 0; k < 100; k++) CatCoat.adopted(random)};

    expect(drawn, expected);
  });

  group('choosing a theme', () {
    test('gives the cat its coat the first time', () {
      final expected = CatCoat.adopted(Random(7));

      final changed = linkThemeChange(
        const Settings(),
        LinkTheme.cat,
        random: Random(7),
      );

      expect(changed?.linkTheme, LinkTheme.cat);
      expect(changed?.catCoat, expected);
    });

    test('leaves the cat the coat it has', () {
      const expected = {CatCoat.calico};

      final coats = {
        for (var seed = 0; seed < 20; seed++)
          linkThemeChange(
            const Settings(catCoat: CatCoat.calico),
            LinkTheme.cat,
            random: Random(seed),
          )?.catCoat,
      };

      expect(coats, expected);
    });

    test('draws no coat for another theme, and keeps the one there is', () {
      const expected = [null, CatCoat.grey];

      final coats = [
        for (final coat in expected)
          linkThemeChange(
            Settings(linkTheme: LinkTheme.nightRoad, catCoat: coat),
            LinkTheme.city,
            random: Random(1),
          )?.catCoat,
      ];

      expect(coats, expected);
    });

    test('changes nothing when it is the one shown', () {
      const Settings? expected = null;

      final changed = linkThemeChange(
        const Settings(linkTheme: LinkTheme.cat),
        LinkTheme.cat,
        random: Random(1),
      );

      expect(changed, expected);
    });
  });
}
