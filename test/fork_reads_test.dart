import 'package:custos_mobile/chain.dart';
import 'package:custos_mobile/data/indexer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:wallet/wallet.dart' show EthereumAddress;
import 'package:web3dart/web3dart.dart';

// Read-only checks against the running dev fork (dev-fork.sh). Skip if it's down.
const rpc = 'http://127.0.0.1:8546';
const vault = '0x8679A1e148de84ad08187CE4AF0FE063b6991321';

void main() {
  test('vault screen reads', () async {
    final c = Chain(Uri.parse(rpc));
    final s = await c.vaultState(vault, EthereumAddress.fromHex('0x${'1' * 40}'));
    debugPrint('balance ${formatUnits(s.balance)} frozen ${s.frozen} left ${formatUnits(s.remainingToday)} '
        'cap ${formatUnits(s.maxPerPayment)} min ${s.minSellerScore} expiry ${s.expiry}');
    c.dispose();
  });

  test('history, sellers and mandate check', () async {
    final client = Web3Client(rpc, http.Client());
    final idx = ChainIndex(client, vault, 4798729);
    await idx.sync();
    debugPrint('escrows ${idx.escrows.length}, outcomes ${idx.feedback.length}, mandate nonce ${idx.mandate?.nonce}');
    for (final e in idx.escrowList.take(5)) {
      debugPrint('  #${e.id} ${e.status} ${formatUnits(e.amount)} -> ${e.seller.eip55With0x} steps ${e.steps.length} at ${e.lastAt}');
    }
    if (idx.escrows.isNotEmpty) {
      debugPrint('score of first seller: ${await idx.scoreOf(idx.escrowList.first.seller)}');
    }
    final m = await idx.checkMandate();
    debugPrint('mandate matches=${m.matches} nonce=${m.nonce} sellers=${m.sellers?.length}');
    client.dispose();
  });
}
