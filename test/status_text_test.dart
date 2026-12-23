import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/status_text.dart';
import 'package:orthanc/window_status.dart';

void main() {
  final now = DateTime(2026, 12, 23, 12);

  test('words an age in its largest whole unit', () {
    const expected = ['just now', '47m ago', '3h ago', '2d ago'];
    const ages = [
      Duration(seconds: 59),
      Duration(minutes: 47),
      Duration(hours: 3, minutes: 59),
      Duration(days: 2, hours: 5),
    ];

    final result = [for (final age in ages) agoText(now.subtract(age), now)];

    expect(result, expected);
  });

  test('takes a time ahead of the clock as just now', () {
    const expected = 'just now';

    expect(agoText(now.add(const Duration(hours: 1)), now), expected);
  });

  test('details each window with what is known of its reset', () {
    const expected =
        'personal\n'
        '5h: 82% left, resets in 2h\n'
        '7d: 44% left, reset since\n'
        'Updated 1m ago';
    final quota = AccountQuota(
      account: 'personal',
      updatedAt: now.subtract(const Duration(minutes: 1)),
      fiveHour: QuotaWindow(
        remainingPercent: 82,
        resetsAt: now.add(const Duration(hours: 2)),
      ),
      sevenDay: QuotaWindow(
        remainingPercent: 44,
        resetsAt: now.subtract(const Duration(hours: 1)),
      ),
    );

    expect(quotaDetail(quota, now), expected);
  });

  test('leaves out a window or a reset that is not known', () {
    const expected = 'personal\n7d: 44% left\nUpdated just now';
    final quota = AccountQuota(
      account: 'personal',
      updatedAt: now,
      sevenDay: const QuotaWindow(remainingPercent: 44),
    );

    expect(quotaDetail(quota, now), expected);
  });
}
