import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_village_art.dart';
import 'package:orthanc/link_village_layout.dart';

void main() {
  test('every village wears every kind of front', () {
    final expected = VillageFront.values.toSet();

    for (var seed = 0; seed < 50; seed++) {
      final fronts = {
        for (final b in VillageLayout.roll(seed).buildings)
          VillageArt.frontOf(b),
      };

      expect(fronts, expected, reason: 'seed $seed');
    }
  });

  test('every kind of front is used', () {
    final expected = VillageFront.values.toSet();

    final fronts = {
      for (var seed = 0; seed < 50; seed++)
        for (final b in VillageLayout.roll(seed).buildings)
          VillageArt.frontOf(b),
    };

    expect(fronts, expected);
  });
}
