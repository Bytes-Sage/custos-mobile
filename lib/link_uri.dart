import 'config.dart';

/// The data inside the web app's QR code:
/// `custos://link?v=1&chain=<id>&vault=<addr>&factory=<addr>&rpc=<url>&api=<url>`
class LinkData {
  const LinkData({
    required this.chain,
    required this.vault,
    required this.rpc,
    required this.api,
  });

  final ChainInfo chain;
  final String vault;
  final Uri rpc;
  final Uri? api;

  /// True when the RPC points at the computer itself. A phone can't reach
  /// that, so the user must enter the computer's Wi-Fi IP (dev fork only).
  bool get rpcIsLocal => _isLocalHost(rpc.host);

  LinkData withHost(String host) => LinkData(
        chain: chain,
        vault: vault,
        rpc: rpc.replace(host: host),
        api: api != null && _isLocalHost(api!.host) ? api!.replace(host: host) : api,
      );

  static LinkData parse(String text) {
    final uri = Uri.tryParse(text.trim());
    if (uri == null || uri.scheme != 'custos' || uri.host != 'link') {
      throw const FormatException('This is not a Custos link QR code.');
    }
    final q = uri.queryParameters;
    if (q['v'] != '1') {
      throw const FormatException('This link was made by a newer web app. Update the phone app.');
    }
    final chainId = int.tryParse(q['chain'] ?? '');
    final chain = knownChains[chainId];
    if (chain == null) {
      throw FormatException('Unknown network (chain ${q['chain']}).');
    }
    final vault = q['vault'] ?? '';
    if (!RegExp(r'^0x[0-9a-fA-F]{40}$').hasMatch(vault)) {
      throw const FormatException('The vault address in the QR code is not valid.');
    }
    final rpc = Uri.tryParse(q['rpc'] ?? '');
    if (rpc == null || !(rpc.scheme == 'http' || rpc.scheme == 'https')) {
      throw const FormatException('The RPC address in the QR code is not valid.');
    }
    if (_isLocalHost(rpc.host) && !chain.devOnly) {
      throw const FormatException('A real-network link must not use a local RPC.');
    }
    final api = q['api'] == null || q['api']!.isEmpty ? null : Uri.tryParse(q['api']!);
    return LinkData(chain: chain, vault: vault, rpc: rpc, api: api);
  }
}

bool _isLocalHost(String h) =>
    h == 'localhost' || h.startsWith('127.') || h == '0.0.0.0';
