import 'package:web3dart/web3dart.dart';

import 'guardian_key.dart';
import 'link_uri.dart';

/// A vault this phone has linked to, plus the phone's guardian key.
class LinkedVault {
  const LinkedVault({required this.link, required this.key});

  /// Link data with the RPC already pointed at a reachable host.
  final LinkData link;
  final EthPrivateKey key;

  /// Restores the saved link on app start. Null if the phone isn't linked.
  static Future<LinkedVault?> restore() async {
    try {
      final (uri, host) = await SavedLink.load();
      if (uri == null) return null;
      var link = LinkData.parse(uri);
      if (link.rpcIsLocal && host != null && host.isNotEmpty) link = link.withHost(host);
      return LinkedVault(link: link, key: await GuardianKey.loadOrCreate());
    } catch (_) {
      return null;
    }
  }
}
