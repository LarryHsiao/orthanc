import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/font_zoom.dart';
import 'package:orthanc/settings.dart';

void main() {
  test('an unset size grows one step from the default', () {
    const expected = 14.0;

    final zoomed = zoomedSettings(const Settings(), FontZoom.larger);

    expect(zoomed?.fontSize, expected);
  });

  test('a set size shrinks one step', () {
    const expected = 19.0;

    final zoomed = zoomedSettings(
      const Settings(fontSize: 20),
      FontZoom.smaller,
    );

    expect(zoomed?.fontSize, expected);
  });

  test('the largest size cannot grow, so nothing is saved', () {
    const Settings? expected = null;

    final zoomed = zoomedSettings(
      const Settings(fontSize: 32),
      FontZoom.larger,
    );

    expect(zoomed, expected);
  });

  test('the smallest size cannot shrink, so nothing is saved', () {
    const Settings? expected = null;

    final zoomed = zoomedSettings(
      const Settings(fontSize: 8),
      FontZoom.smaller,
    );

    expect(zoomed, expected);
  });

  test('reset goes back to the unset size', () {
    const double? expected = null;

    final zoomed = zoomedSettings(const Settings(fontSize: 20), FontZoom.reset);

    expect(zoomed, isNotNull);
    expect(zoomed!.fontSize, expected);
  });

  test('reset of an unset size saves nothing', () {
    const Settings? expected = null;

    final zoomed = zoomedSettings(const Settings(), FontZoom.reset);

    expect(zoomed, expected);
  });

  test('zooming keeps the other settings', () {
    const expected = '/bin/fish';

    final zoomed = zoomedSettings(
      const Settings(executablePath: expected, linkOpen: true),
      FontZoom.larger,
    );

    expect(zoomed?.executablePath, expected);
    expect(zoomed?.linkOpen, isTrue);
  });
}
