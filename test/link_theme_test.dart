import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/link_theme.dart';

void main() {
  test('the themes read in the menu\'s order', () {
    const expected = [
      'Heartbeat',
      'Sequencer',
      'Neural Link',
      'City at Night',
      'Night Sky',
      'Village',
      'Warp Drive',
      'Power Grid',
      'Night Train',
      'Night Road',
      'Cat',
    ];

    expect([for (final theme in LinkTheme.values) theme.label], expected);
  });

  test('the next theme follows in order', () {
    const expected = LinkTheme.sequencer;

    expect(LinkTheme.heartbeat.next, expected);
  });

  test('the next after the last comes round to the first', () {
    const expected = LinkTheme.heartbeat;

    expect(LinkTheme.cat.next, expected);
  });

  test('the previous before the first comes round to the last', () {
    const expected = LinkTheme.cat;

    expect(LinkTheme.heartbeat.previous, expected);
  });
}
