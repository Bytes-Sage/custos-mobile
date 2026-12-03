import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:wallet/wallet.dart' show EthereumAddress;
import 'package:web3dart/web3dart.dart';

import 'chain.dart';
import 'guardian_key.dart';
import 'link_uri.dart';
import 'theme/motion.dart';
import 'theme/tokens.dart';
import 'theme/widgets.dart';

enum _Step { scan, host, checking, confirmOwner, showKey, linked }

/// "Link your vault": scan the web app's QR, check it, make the guardian key.
class LinkScreen extends StatefulWidget {
  const LinkScreen({super.key});

  @override
  State<LinkScreen> createState() => _LinkScreenState();
}

class _LinkScreenState extends State<LinkScreen> {
  _Step _step = _Step.scan;
  String? _rawLink;
  LinkData? _link;
  EthereumAddress? _owner;
  EthPrivateKey? _key;
  String? _error;
  String? _status;
  bool _busy = false;
  final _hostCtrl = TextEditingController(text: '10.0.2.2');
  final _pasteCtrl = TextEditingController();

  @override
  void dispose() {
    _hostCtrl.dispose();
    _pasteCtrl.dispose();
    super.dispose();
  }

  void _onLink(String text) {
    if (_step != _Step.scan) return;
    try {
      final link = LinkData.parse(text);
      setState(() {
        _rawLink = text.trim();
        _link = link;
        _error = null;
        _step = link.rpcIsLocal ? _Step.host : _Step.checking;
      });
      if (!link.rpcIsLocal) _verify();
    } on FormatException catch (e) {
      setState(() => _error = e.message);
    }
  }

  /// Checks the vault against the app's OWN built-in factory, not the QR's.
  Future<void> _verify() async {
    final link = _link!;
    setState(() {
      _step = _Step.checking;
      _error = null;
    });
    final chain = Chain(link.rpc);
    try {
      final id = await chain.chainId();
      if (id != link.chain.id) {
        throw 'The RPC is on chain $id, but the QR code says ${link.chain.id}.';
      }
      final owner = await chain.ownerOf(link.vault);
      final vaults = await chain.vaultsOf(link.chain.factory, owner);
      final vault = EthereumAddress.fromHex(link.vault);
      if (!vaults.contains(vault)) {
        throw 'This vault was not made by the Custos factory. Do not link it.';
      }
      setState(() {
        _owner = owner;
        _step = _Step.confirmOwner;
      });
    } catch (e) {
      setState(() {
        _error = 'Could not check the vault: $e';
        _step = _Step.scan;
      });
    } finally {
      chain.dispose();
    }
  }

  Future<void> _makeKey() async {
    final key = await GuardianKey.loadOrCreate();
    await SavedLink.save(_rawLink!, _link!.rpcIsLocal ? _hostCtrl.text.trim() : null);
    setState(() {
      _key = key;
      _step = _Step.showKey;
    });
  }

  /// Reads guardian() from the chain. "Linked" only if it is this phone's key.
  Future<void> _checkLinked() async {
    final link = _link!.rpcIsLocal ? _link!.withHost(_hostCtrl.text.trim()) : _link!;
    setState(() {
      _busy = true;
      _status = null;
    });
    final chain = Chain(link.rpc);
    try {
      final g = await chain.guardianOf(link.vault);
      if (g == _key!.address) {
        setState(() => _step = _Step.linked);
      } else {
        setState(() => _status = g == EthereumAddress.fromHex('0x${'0' * 40}')
            ? 'Not linked yet. Paste the address on the web app and click "Link phone".'
            : 'The vault has a different guardian (${_short(g.eip55With0x)}).');
      }
    } catch (e) {
      setState(() => _status = 'Could not read the chain: $e');
    } finally {
      chain.dispose();
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Link your vault'),
        actions: [
          if (_link != null)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: _NetworkPill(name: _link!.chain.name),
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Progress(step: _step.index, total: _Step.values.length - 1, color: c.accent, track: c.border),
              const SizedBox(height: 20),
              Expanded(
                child: StepSwitcher(
                  child: KeyedSubtree(
                    key: ValueKey(_step),
                    child: switch (_step) {
                      _Step.scan => _scanView(),
                      _Step.host => _hostView(),
                      _Step.checking => _checkingView(),
                      _Step.confirmOwner => _ownerView(),
                      _Step.showKey => _keyView(),
                      _Step.linked => _linkedView(),
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _title(String t, String sub) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: context.c.text, letterSpacing: -.3)),
          const SizedBox(height: 6),
          Text(sub, style: TextStyle(fontSize: 14, color: context.c.muted, height: 1.4)),
        ],
      );

  Widget _scanView() => ListView(
        children: [
          _title('Scan the QR code', 'On the web app, open Settings → Mobile.'),
          const SizedBox(height: 16),
          Entrance(
            kind: Enter.pop,
            child: AspectRatio(
              aspectRatio: 1,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(R.panel),
                  border: Border.all(color: context.c.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: MobileScanner(
                  onDetect: (cap) {
                    final v = cap.barcodes.firstOrNull?.rawValue;
                    if (v != null) _onLink(v);
                  },
                ),
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Shake(trigger: _error, child: Entrance(kind: Enter.fade, child: ErrorCard(message: _error!))),
          ],
          const SizedBox(height: 20),
          const Label('NO CAMERA? (EMULATOR)'),
          const SizedBox(height: 8),
          TextField(
            controller: _pasteCtrl,
            style: const TextStyle(fontFamily: fontMono, fontSize: 13),
            decoration: const InputDecoration(labelText: 'Paste the custos:// link'),
          ),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: () => _onLink(_pasteCtrl.text), child: const Text('Use link')),
        ],
      );

  Widget _hostView() => ListView(
        children: [
          _title("Your computer's IP",
              'This link points at your computer (dev fork). Enter its Wi-Fi IP. On the Android emulator, use 10.0.2.2.'),
          const SizedBox(height: 16),
          TextField(
            controller: _hostCtrl,
            keyboardType: TextInputType.url,
            style: const TextStyle(fontFamily: fontMono),
            decoration: const InputDecoration(labelText: 'Computer IP'),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () {
              _link = _link!.withHost(_hostCtrl.text.trim());
              _verify();
            },
            child: const Text('Continue'),
          ),
        ],
      );

  Widget _checkingView() => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ScanPulse(
            color: context.c.accent,
            child: Icon(Icons.shield_outlined, size: 40, color: context.c.accent),
          ),
          const SizedBox(height: 12),
          Text('Checking the vault on the chain…', style: TextStyle(color: context.c.muted)),
        ]),
      );

  Widget _ownerView() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title('Is this your vault?', 'Only continue if the owner below is your wallet.'),
          const SizedBox(height: 16),
          Entrance(
            kind: Enter.fade,
            child: CCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                CChip(label: 'Made by the Custos factory ✓', color: context.c.ok),
                const SizedBox(height: 16),
                const Label('OWNER WALLET'),
                const SizedBox(height: 6),
                Mono(_owner!.eip55With0x),
                const SizedBox(height: 14),
                const Label('VAULT'),
                const SizedBox(height: 6),
                Mono(_link!.vault),
              ]),
            ),
          ),
          const Spacer(),
          FilledButton(onPressed: _makeKey, child: const Text('Yes, this is my wallet')),
          const SizedBox(height: 6),
          TextButton(onPressed: () => setState(() => _step = _Step.scan), child: const Text('No, go back')),
        ],
      );

  Widget _keyView() {
    final c = context.c;
    final addr = _key!.address.eip55With0x;
    return ListView(
      children: [
        _title("Your phone's key", 'Add this address on the web app to link the phone.'),
        const SizedBox(height: 16),
        Entrance(
          kind: Enter.pop,
          child: CCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Label('GUARDIAN ADDRESS'),
              const SizedBox(height: 6),
              Mono(addr, size: 14),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text('Copy address'),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: addr));
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Address copied')));
                },
              ),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Entrance(
          delay: Motion.stagger,
          child: CCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Label('ON THE WEB APP (SETTINGS → MOBILE)'),
              const SizedBox(height: 8),
              Text('1. Paste this address and click "Link phone".\n'
                  '2. Click "Send 0.01 tQDAY" so the phone can pay gas for a freeze.',
                  style: TextStyle(color: c.text2, height: 1.5)),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Entrance(
          delay: Motion.stagger * 2,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.ac_unit_rounded, size: 16, color: c.frozen),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'This key can only FREEZE the vault. It can never unfreeze, withdraw, change rules or pay. '
                'If you uninstall the app, the key is lost: just link a new one.',
                style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.45),
              ),
            ),
          ]),
        ),
        if (_status != null) ...[
          const SizedBox(height: 12),
          Shake(trigger: _status, child: Entrance(child: ErrorCard(message: _status!))),
        ],
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _busy ? null : _checkLinked,
          child: Text(_busy ? 'Checking…' : 'I did it, check the link'),
        ),
      ],
    );
  }

  Widget _linkedView() => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Entrance(
            kind: Enter.pop,
            child: ScanPulse(
              color: context.c.ok,
              child: Icon(Icons.verified_rounded, size: 56, color: context.c.ok),
            ),
          ),
          const SizedBox(height: 12),
          Entrance(
            delay: Motion.stagger,
            child: Text('Linked ✓', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: context.c.text)),
          ),
          const SizedBox(height: 8),
          Entrance(
            delay: Motion.stagger * 2,
            child: Text('The chain says this phone is the vault guardian.',
                textAlign: TextAlign.center, style: TextStyle(color: context.c.muted)),
          ),
        ]),
      );
}

/// `.pill` with the live dot, like the web top bar.
class _NetworkPill extends StatelessWidget {
  const _NetworkPill({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: c.pillBg,
        borderRadius: BorderRadius.circular(R.chip),
        border: Border.all(color: c.border),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const LiveDot(),
        const SizedBox(width: 8),
        Text(name, style: TextStyle(fontSize: 12, color: c.text2)),
      ]),
    );
  }
}

/// Thin step bar that fills (web `grow`).
class _Progress extends StatelessWidget {
  const _Progress({required this.step, required this.total, required this.color, required this.track});
  final int step, total;
  final Color color, track;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(R.chip),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: step / total),
          duration: Motion.normal,
          curve: Motion.easeOut,
          builder: (context, v, _) =>
              LinearProgressIndicator(value: v, minHeight: 3, color: color, backgroundColor: track),
        ),
      );
}

String _short(String a) => '${a.substring(0, 6)}…${a.substring(a.length - 4)}';
