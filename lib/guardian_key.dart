import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:web3dart/web3dart.dart';

/// The phone's guardian key. It is kept in Android Keystore-backed storage
/// and never leaves the phone. On-chain it can only call `freeze()`.
class GuardianKey {
  static const _storage = FlutterSecureStorage();
  static const _keyName = 'guardian_private_key';
  static Future<EthPrivateKey> loadOrCreate() async {
    final hex = await _storage.read(key: _keyName);
    if (hex != null) return EthPrivateKey.fromHex(hex);
    final key = EthPrivateKey.createRandom(Random.secure());
    await _storage.write(
      key: _keyName,
      value: key.privateKey
          .map((b) => b.toRadixString(16).padLeft(2, '0'))
          .join(),
    );
    return key;
  }
}

/// The linked vault, saved so the app remembers it after a restart.
class SavedLink {
  static const _storage = FlutterSecureStorage();

  /// [host] is the computer's IP when the link uses a local RPC (dev fork).
  static Future<void> save(String uri, String? host) async {
    await _storage.write(key: 'link_uri', value: uri);
    await _storage.write(key: 'link_host', value: host);
  }

  static Future<(String?, String?)> load() async => (
    await _storage.read(key: 'link_uri'),
    await _storage.read(key: 'link_host'),
  );
}

/// Removes the link and the guardian key from this phone ("Unlink this phone").
Future<void> forgetPhone() async {
  const s = FlutterSecureStorage();
  await s.delete(key: 'link_uri');
  await s.delete(key: 'link_host');
  await s.delete(key: 'guardian_private_key');
}
