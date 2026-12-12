import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_village_art.dart';
import 'package:orthanc/link_village_layout.dart';

void main() {
  test('neighbouring houses in a row never share a front', () {
    const expected = <String>[];

    final alike = [
      for (var seed = 0; seed < 50; seed++)
        for (final buildings in [VillageLayout.roll(seed).buildings])
          for (final a in buildings)
            for (final b in buildings)
              if (a.row == b.row &&
                  b.lot == a.lot + 1 &&
                  VillageArt.frontOf(a) == VillageArt.frontOf(b))
                'seed $seed: ${a.trade} and ${b.trade}',
    ];

    expect(alike, expected);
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
