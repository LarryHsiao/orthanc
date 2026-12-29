import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/status_fit.dart';

void main() {
  // Three servers take 100 + 12 + 100 + 12 + 100 = 324, and with the gauges,
  // the weather and the gaps the whole bar takes 324 + 14 + 100 + 80 + 14 + 90.
  const whole = 622.0;
  const withoutWeather = whole - 90 - statusGroupGap;
  const withoutGauges = withoutWeather - 80;

  (bool, bool, int) fit(double width, {int servers = 3}) {
    final result = statusFit(
      width: width,
      servers: List.filled(servers, 100),
      quotas: 100,
      gauges: 80,
      weather: 90,
      more: 20,
    );
    return (result.showsWeather, result.showsGauges, result.shownServers);
  }

  test('shows everything when it just fits', () {
    const expected = (true, true, 3);

    expect(fit(whole), expected);
  });

  test('draws the quote only in the room everything else leaves', () {
    // A gap sets the quote off from the servers.
    const room = whole + statusGroupGap + 120;
    bool shows(double width) => statusFit(
      width: width,
      servers: List.filled(3, 100),
      quotas: 100,
      gauges: 80,
      weather: 90,
      more: 20,
    ).showsQuote;
    const expected = [true, false, false];

    final result = [shows(room), shows(room - 1), shows(whole - 1)];

    expect(result, expected);
  });

  test('gives up the weather first', () {
    const expected = (false, true, 3);

    expect(fit(whole - 1), expected);
    expect(fit(withoutWeather), expected);
  });

  test('gives up the gauges next', () {
    const expected = (false, false, 3);

    expect(fit(withoutWeather - 1), expected);
    expect(fit(withoutGauges), expected);
  });

  test('then moves servers to the menu, from the last one on', () {
    const expected = (false, false, 2);

    expect(fit(withoutGauges - 1), expected);
  });

  test('cuts the only name left short before it goes too', () {
    const expectedCut = (false, false, 1);
    const expectedNone = (false, false, 0);
    // The gap, the quotas, the gap before the menu button, and the button.
    const besides = 14.0 + 100 + 12 + 20;

    expect(fit(besides + 60), expectedCut);
    expect(fit(besides + 59), expectedNone);
  });

  test('needs no room for the menu button with one server', () {
    const expected = (false, false, 1);

    expect(fit(14.0 + 100 + 60, servers: 1), expected);
  });
}
