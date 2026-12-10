import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:wallet/wallet.dart' show EthereumAddress;
import 'package:web3dart/web3dart.dart';

import '../chain.dart';
import '../guardian_key.dart';
import '../link_uri.dart';
import '../linked_vault.dart';
import '../theme/motion.dart';
import '../theme/tokens.dart';
import '../theme/widgets.dart';
import '../widgets/haptics.dart';
import '../widgets/latch.dart';

/// "Link your vault": 6 steps, as in the prototype.
///   0 scan  1 computer IP (dev fork only)  2 checks  3 owner  4 key  5 link on web  6 linked
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.onLinked, required this.onBack});
  final ValueChanged<LinkedVault> onLinked;
  final VoidCallback onBack;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

enum _Check { pending, running, done, failed }

class _SetupScreenState extends State<SetupScreen> {
  int _step = 0;
  String? _rawLink;
  LinkData? _link;
  String? _error;
  final _paste = TextEditingController();
  final _host = TextEditingController(text: '10.0.2.2');

  // Step 2: real checks, run one after another.
  final _checks = List.filled(4, _Check.pending);
  final _checkText = <String>['', '', '', ''];
  EthereumAddress? _owner;

  // Step 4/5
  EthPrivateKey? _key;
  bool _makingKey = false;
  Timer? _poll;
  String? _pollNote;

  @override
  void dispose() {
    _poll?.cancel();
    _paste.dispose();
    _host.dispose();
    super.dispose();
  }

  void _setStep(int n) {
    _poll?.cancel();
    setState(() {
      _step = n;
      _error = null;
    });
    if (n == 2) _runChecks();
    if (n == 5) _startPolling();
    if (n == 6) Haptics.clunk();
  }

  void _back() {
    if (_step == 0) return widget.onBack();
    if (_step == 2 && !(_link?.rpcIsLocal ?? false)) return _setStep(0);
    if (_step == 6) return;
    _setStep(_step - 1);
  }

  // ── step 0 ──
  void _onLink(String text) {
    if (_step != 0) return;
    try {
      final link = LinkData.parse(text);
      _rawLink = text.trim();
      _link = link;
      Haptics.tick();
      _setStep(link.rpcIsLocal ? 1 : 2);
    } on FormatException catch (e) {
      Haptics.doubleBuzz();
      setState(() => _error = e.message);
    }
  }

  LinkData get _reachable => _link!.rpcIsLocal ? _link!.withHost(_host.text.trim()) : _link!;

  // ── step 2: the phone checks the chain itself ──
  Future<void> _runChecks() async {
    final link = _reachable;
    setState(() {
      _checks.fillRange(0, 4, _Check.pending);
      _checkText
        ..[0] = 'Vault found at ${shortAddr(link.vault)}'
        ..[1] = 'Network: ${link.chain.name} · chain ${link.chain.id}'
        ..[2] = 'Made by the built-in Custos factory'
        ..[3] = 'Owner read from the vault';
    });
    final chain = Chain(link.rpc);
    Future<void> run(int i, Future<void> Function() f) async {
      setState(() => _checks[i] = _Check.running);
      // A short pause so each tick is visible (prototype: ~550 ms apart).
      // Give up after 10 s instead of spinning forever (e.g. a firewall drops the request).
      await Future.wait([f().timeout(const Duration(seconds: 10)), Future.delayed(const Duration(milliseconds: 550))]);
      if (mounted) setState(() => _checks[i] = _Check.done);
    }

    var i = 0;
    try {
      await run(i, () async {
        if (!await chain.hasCode(link.vault)) throw 'There is no contract at this vault address.';
      });
      i = 1;
      await run(i, () async {
        final id = await chain.chainId();
        if (id != link.chain.id) throw 'The network is chain $id, but the code says ${link.chain.id}.';
      });
      i = 2;
      EthereumAddress? owner;
      await run(i, () async {
        owner = await chain.ownerOf(link.vault);
        final vaults = await chain.vaultsOf(link.chain.factory, owner!);
        if (!vaults.contains(EthereumAddress.fromHex(link.vault))) {
          throw 'This vault was not made by the Custos factory. Do not link it.';
        }
      });
      i = 3;
      await run(i, () async {});
      if (mounted) setState(() => _owner = owner);
    } catch (e) {
      if (!mounted) return;
      Haptics.doubleBuzz();
      final msg = e is String
          ? e
          : "Couldn't reach ${link.rpc.host}:${link.rpc.port}. Check the address, that the phone is on the same Wi-Fi, "
              "and that the computer's firewall allows the port.";
      setState(() {
        _checks[i] = _Check.failed;
        _error = msg;
      });
    } finally {
      chain.dispose();
    }
  }

  bool get _checksDone => _checks.every((c) => c == _Check.done);

  // ── step 4 ──
  Future<void> _makeKey() async {
    setState(() => _makingKey = true);
    final key = await GuardianKey.loadOrCreate();
    await SavedLink.save(_rawLink!, _link!.rpcIsLocal ? _host.text.trim() : null);
    await Future.delayed(const Duration(milliseconds: 700)); // let the spinner read
    if (mounted) {
      setState(() {
        _key = key;
        _makingKey = false;
      });
    }
  }

  // ── step 5: wait until the chain says this phone is the guardian ──
  void _startPolling() {
    Future<void> check() async {
      final chain = Chain(_reachable.rpc);
      try {
        final g = await chain.guardianOf(_reachable.vault);
        if (!mounted || _step != 5) return;
        if (g == _key!.address) {
          _setStep(6);
        } else if (g != EthereumAddress.fromHex('0x${'0' * 40}')) {
          setState(() => _pollNote = 'The vault has a different phone linked (${shortAddr(g.eip55With0x)}).');
        }
      } catch (_) {
        if (mounted) setState(() => _pollNote = "Can't reach the network right now. Still trying…");
      } finally {
        chain.dispose();
      }
    }

    check();
    _poll = Timer.periodic(const Duration(seconds: 3), (_) => check());
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(children: [
          // Top bar
          SizedBox(
            height: 56,
            child: Padding(
              padding: const EdgeInsets.only(left: 4, right: 16),
              child: Row(children: [
                if (_step < 6)
                  IconButton(
                      onPressed: _back,
                      tooltip: 'Back',
                      icon: Icon(Icons.arrow_back_rounded, color: c.text),
                      iconSize: 22)
                else
                  const SizedBox(width: 48),
                Expanded(
                    child: Text('Link your vault',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: c.text))),
                Text(_step < 6 ? 'Step ${_step + 1} of 6' : 'Done', style: T.mono(c, 12).copyWith(color: c.text3)),
              ]),
            ),
          ),
          // Orbit latch: fills a segment per step; solid + wave when linked.
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 4),
            child: SizedBox(
              width: 132,
              height: 132,
              child: Stack(alignment: Alignment.center, children: [
                Wave(size: 132, color: c.accent, trigger: _step == 6 ? 1 : null, duration: const Duration(milliseconds: 1100)),
                Latch(
                  size: 120,
                  linking: true,
                  linkProgress: _step / 6,
                  glow: _step == 6,
                  glowOpacity: .3,
                  semanticLabel: 'Linking, step ${_step + 1} of 6',
                ),
              ]),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
              child: StepSwitcher(
                child: KeyedSubtree(
                  key: ValueKey(_step),
                  child: switch (_step) {
                    0 => _scan(c),
                    1 => _ip(c),
                    2 => _checking(c),
                    3 => _ownerStep(c),
                    4 => _keyStep(c),
                    5 => _linkOnWeb(c),
                    _ => _linked(c),
                  },
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _scan(CustosColors c) => ListView(children: [
        const StepHeading('Scan the link code', 'On the web app, open Settings → Mobile → Link a phone.'),
        const SizedBox(height: 16),
        Center(
          child: SizedBox(
            width: 220,
            height: 220,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(R.viewfinder),
              child: Stack(fit: StackFit.expand, children: [
                MobileScanner(onDetect: (cap) {
                  final v = cap.barcodes.firstOrNull?.rawValue;
                  if (v != null) _onLink(v);
                }),
                const _Viewfinder(),
              ]),
            ),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 14),
          Shake(trigger: _error, child: ErrorCard(message: _error!)),
        ],
        const SizedBox(height: 20),
        const Eyebrow('No camera? (emulator)'),
        const SizedBox(height: 8),
        TextField(
          controller: _paste,
          style: T.mono(c, 13),
          decoration: const InputDecoration(labelText: 'Paste the custos:// link'),
        ),
        const SizedBox(height: 10),
        GhostButton(label: 'Use this link', onPressed: () => _onLink(_paste.text)),
      ]);

  /// Pins the last child to the bottom when there is room, scrolls when there isn't (e.g. keyboard open).
  Widget _scrollFill(Widget child) => LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: IntrinsicHeight(child: child),
          ),
        ),
      );

  Widget _ip(CustosColors c) => _scrollFill(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const StepHeading("Your computer's address",
            'Only needed for the local test network. Phone and computer must be on the same Wi-Fi.'),
        const SizedBox(height: 16),
        Text('Computer IP', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.text2)),
        const SizedBox(height: 8),
        TextField(
          controller: _host,
          keyboardType: TextInputType.url,
          style: T.mono(c, 17),
          decoration: const InputDecoration(),
        ),
        const SizedBox(height: 8),
        Text('On the Android emulator use 10.0.2.2. On a real phone, use the computer\'s Wi-Fi IP. '
            'Port ${_link!.rpc.port} comes from the code.', style: T.small(c)),
        const Spacer(),
        PrimaryButton(label: 'Connect', onPressed: () => _setStep(2)),
      ]));

  Widget _checking(CustosColors c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const StepHeading('Checking the vault',
            "Your phone checks the chain itself. It doesn't take the web app's word for it."),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
              color: c.surface, borderRadius: BorderRadius.circular(R.card), border: Border.all(color: c.border)),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            for (var i = 0; i < 4; i++)
              Container(
                constraints: const BoxConstraints(minHeight: 52),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: i == 0 ? Colors.transparent : c.border))),
                child: Row(children: [
                  SizedBox(width: 22, height: 22, child: Center(child: _checkIcon(c, _checks[i]))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(_checkText[i],
                        style: TextStyle(
                            fontSize: 14,
                            height: 1.35,
                            color: switch (_checks[i]) {
                              _Check.done => c.text,
                              _Check.running => c.text2,
                              _Check.failed => c.blocked,
                              _Check.pending => c.text3,
                            })),
                  ),
                ]),
              ),
          ]),
        ),
        if (_error != null) ...[
          const SizedBox(height: 14),
          Shake(trigger: _error, child: ErrorCard(message: _error!)),
        ],
        const Spacer(),
        if (_error != null)
          PrimaryButton(label: 'Try again', onPressed: () => _setStep(2))
        else
          PrimaryButton(label: 'Continue', onPressed: _checksDone ? () => _setStep(3) : null),
      ]);

  Widget _checkIcon(CustosColors c, _Check s) => switch (s) {
        _Check.done => Entrance(
            kind: Enter.pop,
            duration: const Duration(milliseconds: 300),
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(color: CustosColors.tint(c.accent, 18), shape: BoxShape.circle),
              child: Icon(Icons.check_rounded, size: 14, color: c.accent),
            ),
          ),
        _Check.running => const Spinner(),
        _Check.failed => Icon(Icons.close_rounded, size: 18, color: c.blocked),
        _Check.pending =>
          Container(width: 6, height: 6, decoration: BoxDecoration(color: c.text3, shape: BoxShape.circle)),
      };

  Widget _ownerStep(CustosColors c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const StepHeading('Is this your wallet?',
            'This is the owner the vault reports. Compare it with the wallet you use on the web.'),
        const SizedBox(height: 16),
        CCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Eyebrow('Owner wallet'),
            const SizedBox(height: 12),
            GroupedAddress(_owner!.eip55With0x),
            const SizedBox(height: 12),
            Text('Start and end are highlighted. Check every group if you can.', style: T.small(c)),
          ]),
        ),
        const Spacer(),
        PrimaryButton(label: "Yes, that's my wallet", onPressed: () => _setStep(4)),
        const SizedBox(height: 10),
        GhostButton(label: 'No, stop here', onPressed: widget.onBack),
      ]);

  Widget _keyStep(CustosColors c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const StepHeading('Create the guardian key', 'A new key made on this phone. It can freeze the vault and nothing else.'),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: Motion.normal,
          child: _key != null
              ? Entrance(
                  key: const ValueKey('done'),
                  child: CCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Eyebrow('Guardian address (public)'),
                      const SizedBox(height: 10),
                      Text(shortAddr(_key!.address.eip55With0x), style: T.mono(c, 18)),
                      const SizedBox(height: 10),
                      Row(children: [
                        Icon(Icons.check_rounded, size: 16, color: c.accent),
                        const SizedBox(width: 8),
                        Text('Key stored. It never leaves this phone.',
                            style: TextStyle(fontSize: 13, color: c.accent)),
                      ]),
                    ]),
                  ),
                )
              : _makingKey
                  ? CCard(
                      key: const ValueKey('gen'),
                      padding: const EdgeInsets.all(22),
                      child: Row(children: [
                        const Spinner(size: 20),
                        const SizedBox(width: 14),
                        Text('Making the key on this phone…', style: TextStyle(fontSize: 15, color: c.text2)),
                      ]),
                    )
                  : CCard(
                      key: const ValueKey('none'),
                      dashed: true,
                      padding: const EdgeInsets.all(22),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('No key yet', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: c.text)),
                        const SizedBox(height: 6),
                        Text('It is kept in the phone\'s secure storage. It is never shown, exported or logged.',
                            style: T.small(c)),
                      ]),
                    ),
        ),
        const Spacer(),
        PrimaryButton(
          label: _key != null ? 'Continue' : (_makingKey ? 'Creating…' : 'Create guardian key'),
          onPressed: _makingKey ? null : (_key != null ? () => _setStep(5) : _makeKey),
        ),
      ]);

  Widget _linkOnWeb(CustosColors c) {
    final addr = _key!.address.eip55With0x;
    Widget line(String n, String t) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 18, child: Text(n, style: T.mono(c, 14).copyWith(color: c.text3))),
            const SizedBox(width: 6),
            Expanded(child: Text(t, style: TextStyle(fontSize: 14, height: 1.45, color: c.text2))),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const StepHeading('Now link it on the web', 'The owner approves this phone with the owner wallet.'),
      const SizedBox(height: 16),
      CopyRow(value: addr, display: shortAddr(addr)),
      const SizedBox(height: 16),
      line('1', 'Open Settings → Mobile on the web app.'),
      line('2', 'Paste the address and check it matches the one above.'),
      line('3', 'Click "Link phone" and confirm with your owner wallet.'),
      line('4', 'Click "Send 0.01 tQDAY" so this phone can pay for a freeze.'),
      const Spacer(),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Spinner(size: 14),
        const SizedBox(width: 10),
        Flexible(
          child: Text(_pollNote ?? 'Waiting for the chain to confirm…',
              style: T.small(c), textAlign: TextAlign.center),
        ),
      ]),
      const SizedBox(height: 8),
    ]);
  }

  Widget _linked(CustosColors c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Entrance(
          child: Text('Linked ✓', textAlign: TextAlign.center, style: T.h1(c).copyWith(fontSize: 26)),
        ),
        const SizedBox(height: 8),
        Entrance(
          delay: Motion.stagger,
          child: Text('The chain confirms this phone is the vault guardian.',
              textAlign: TextAlign.center, style: T.body(c)),
        ),
        const SizedBox(height: 20),
        Entrance(
          delay: Motion.stagger * 2,
          child: CCard(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.info_outline_rounded, size: 18, color: c.text2),
              const SizedBox(width: 10),
              Expanded(
                child: Text('If you uninstall the app, this key is lost. The owner simply links a new one.',
                    style: TextStyle(fontSize: 13.5, height: 1.45, color: c.text2)),
              ),
            ]),
          ),
        ),
        const Spacer(),
        PrimaryButton(
          label: 'Open my vault',
          onPressed: () => widget.onLinked(LinkedVault(link: _reachable, key: _key!)),
        ),
      ]);
}

/// Accent corner brackets and a moving scan line over the camera.
class _Viewfinder extends StatefulWidget {
  const _Viewfinder();
  @override
  State<_Viewfinder> createState() => _ViewfinderState();
}

class _ViewfinderState extends State<_Viewfinder> with SingleTickerProviderStateMixin {
  late final _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = context.c.accent;
    Widget corner(Alignment al) {
      final top = al.y < 0, left = al.x < 0;
      final side = BorderSide(color: a, width: 3);
      return Align(
        alignment: al,
        child: Container(
          margin: const EdgeInsets.all(18),
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            border: Border(
              top: top ? side : BorderSide.none,
              bottom: top ? BorderSide.none : side,
              left: left ? side : BorderSide.none,
              right: left ? BorderSide.none : side,
            ),
            borderRadius: BorderRadius.only(
              topLeft: top && left ? const Radius.circular(10) : Radius.zero,
              topRight: top && !left ? const Radius.circular(10) : Radius.zero,
              bottomLeft: !top && left ? const Radius.circular(10) : Radius.zero,
              bottomRight: !top && !left ? const Radius.circular(10) : Radius.zero,
            ),
          ),
        ),
      );
    }

    return IgnorePointer(
      child: Stack(children: [
        corner(Alignment.topLeft),
        corner(Alignment.topRight),
        corner(Alignment.bottomLeft),
        corner(Alignment.bottomRight),
        AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) {
            // ease-in-out between 14% and 82% of the height and back.
            final t = Curves.easeInOut.transform(1 - (2 * _ctrl.value - 1).abs());
            return Positioned(
              left: 26,
              right: 26,
              top: 220 * (.14 + .68 * t),
              child: Container(
                height: 2,
                decoration: BoxDecoration(color: a, boxShadow: [BoxShadow(color: a, blurRadius: 12)]),
              ),
            );
          },
        ),
      ]),
    );
  }
}
