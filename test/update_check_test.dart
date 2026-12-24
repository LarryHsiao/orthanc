import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/update_check.dart';

void main() {
  test('a manual check sets the feed, then checks in the foreground', () async {
    final calls = <String>[];
    final expected = ['feed:$appcastFeedUrl', 'check:false'];

    await checkForUpdates(
      inBackground: false,
      setFeedUrl: (url) async => calls.add('feed:$url'),
      check: ({bool? inBackground}) async => calls.add('check:$inBackground'),
    );

    expect(calls, expected);
  });

  test('the launch check asks the updater to stay in the background', () async {
    final calls = <String>[];
    final expected = ['feed:$appcastFeedUrl', 'check:true'];

    await checkForUpdates(
      inBackground: true,
      setFeedUrl: (url) async => calls.add('feed:$url'),
      check: ({bool? inBackground}) async => calls.add('check:$inBackground'),
    );

    expect(calls, expected);
  });

  test('a failing updater is swallowed, not thrown', () async {
    await expectLater(
      checkForUpdates(
        inBackground: false,
        setFeedUrl: (_) async => throw Exception('no feed'),
        check: ({bool? inBackground}) async {},
      ),
      completes,
    );
  });
}
