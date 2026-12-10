/// Networks the app knows, with their built-in factory addresses.
///
/// The factory address from the QR code is never trusted on its own: a vault
/// is only accepted if THIS factory says it made it.
class ChainInfo {
  const ChainInfo({
    required this.id,
    required this.name,
    required this.factory,
    required this.explorer,
    required this.deployBlock,
    this.devOnly = false,
  });

  final int id;
  final String name;
  final String factory;
  /// Block where the Custos contracts were deployed: never scan before it.
  final int deployBlock;
  final String explorer;
  final bool devOnly;
}

const knownChains = <int, ChainInfo>{
  44005: ChainInfo(
    id: 44005,
    name: 'Aevum',
    // From custos-backend contracts/deployments/aevum.json.
    // NOTE: this is the OLD stack (no guardian). Update after the redeploy.
    factory: '0x4c27c984AF03a71E89362683940F9d054D5d14c9',
    explorer: 'https://explorer-test.qday.info',
    deployBlock: 4257211,
  ),
  31337: ChainInfo(
    id: 31337,
    name: 'Custos local fork',
    // From contracts/deployments/fork.json. Changes on every
    // `dev-fork.sh --redeploy`, so update it then.
    factory: '0x8243245F5d0d13949009C63a13b782946510e72e',
    explorer: '',
    deployBlock: 4798729,
    devOnly: true,
  ),
};
