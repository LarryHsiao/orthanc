import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The API tokens, one per Jira site host. Filing them by host means that
/// pointing the settings at another site never sends it this site's token.
abstract interface class JiraTokens {
  /// The token saved for [host], or null when there is none to be had.
  Future<String?> read(String host);

  Future<void> write(String host, String token);

  Future<void> delete(String host);
}

/// Tokens held by the operating system: Keychain on macOS, Credential
/// Manager's keys on Windows.
class KeychainJiraTokens implements JiraTokens {
  const KeychainJiraTokens();

  // The data-protection keychain wants an entitlement backed by a
  // provisioning profile, which this app ships without.
  static const _storage = FlutterSecureStorage(
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );

  String _key(String host) => 'orthanc.jira.$host';

  @override
  Future<String?> read(String host) async {
    try {
      return await _storage.read(key: _key(host));
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<void> write(String host, String token) =>
      _storage.write(key: _key(host), value: token);

  @override
  Future<void> delete(String host) => _storage.delete(key: _key(host));
}
