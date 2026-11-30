import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/jira_tokens.dart';

void main() {
  // No plugin is registered under `flutter test`, which is the failure a
  // build without the keychain plugin would meet.
  test('reading with no keychain to reach is no token', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const String? expected = null;

    final token = await const KeychainJiraTokens().read('team.atlassian.net');

    expect(token, expected);
  });

  test('a keychain that refuses to be read is no token', () async {
    final messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    const channel = MethodChannel(
      'plugins.it_nomads.com/flutter_secure_storage',
    );
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => throw PlatformException(code: 'denied'),
    );
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    const String? expected = null;

    final token = await const KeychainJiraTokens().read('team.atlassian.net');

    expect(token, expected);
  });
}
