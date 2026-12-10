import 'package:flutter/foundation.dart';
import 'package:custos_mobile/chain.dart';
import 'package:custos_mobile/config.dart';
import 'package:custos_mobile/link_uri.dart';
import 'package:flutter_test/flutter_test.dart';

const forkVault = '0x8679A1e148de84ad08187CE4AF0FE063b6991321';

void main() {
  test('parses a fork link and rejects bad ones', () {
    final l = LinkData.parse('custos://link?v=1&chain=31337&vault=$forkVault'
        '&factory=0x0000000000000000000000000000000000000001&rpc=http://127.0.0.1:8546&api=http://localhost:5000');
    expect(l.rpcIsLocal, true);
    expect(l.withHost('10.0.2.2').rpc.toString(), 'http://10.0.2.2:8546');
    expect(l.withHost('10.0.2.2').api.toString(), 'http://10.0.2.2:5000');
    expect(() => LinkData.parse('https://evil.example'), throwsFormatException);
    expect(() => LinkData.parse('custos://link?v=1&chain=1&vault=$forkVault&rpc=https://x'),
        throwsFormatException);
    expect(() => LinkData.parse('custos://link?v=1&chain=44005&vault=$forkVault&rpc=http://127.0.0.1:8546'),
        throwsFormatException);
  });

  // Needs the dev fork running (dev-fork.sh). Read-only.
  test('fork vault was made by the built-in factory', () async {
    final c = Chain(Uri.parse('http://127.0.0.1:8546'));
    expect(await c.chainId(), 31337);
    final owner = await c.ownerOf(forkVault);
    final vaults = await c.vaultsOf(knownChains[31337]!.factory, owner);
    debugPrint('owner ${owner.eip55With0x}, guardian ${(await c.guardianOf(forkVault)).eip55With0x}');
    expect(vaults.map((v) => v.eip55With0x.toLowerCase()), contains(forkVault.toLowerCase()));
    c.dispose();
  });
}
