import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/working_ring.dart';

void main() {
  Future<void> pumpRing(WidgetTester tester) {
    return tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: WorkingRing(color: Colors.white, semanticsLabel: 'working'),
        ),
      ),
    );
  }

  testWidgets('takes the footprint of the glyph it replaces', (tester) async {
    const expected = Size(WorkingRing.size, WorkingRing.size);

    await pumpRing(tester);

    expect(tester.getSize(find.byType(WorkingRing)), expected);
  });

  testWidgets('sweeps without a known end', (tester) async {
    await pumpRing(tester);

    final ring = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );

    expect(ring.value, isNull);
  });

  testWidgets('tells assistive tech what it is', (tester) async {
    const expected = 'working';
    await pumpRing(tester);

    final ring = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );

    expect(ring.semanticsLabel, expected);
  });
}
