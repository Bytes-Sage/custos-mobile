import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../chain.dart';
import '../data/vault_data.dart';
import '../linked_vault.dart';
import '../theme/motion.dart';
import '../theme/tokens.dart';
import '../theme/widgets.dart';
import '../widgets/haptics.dart';
import '../widgets/latch.dart';
import '../widgets/toast.dart';

enum _Fs { idle, holding, sending, failed }

/// Vault (home): live latch, balance, today's budget, quick facts,
/// hold-to-freeze and the phone's gas. All numbers come from the chain.
class VaultScreen extends StatefulWidget {
  const VaultScreen({super.key, required this.vault, required this.onNetwork});
  final LinkedVault vault;

  /// Reports whether the chain is reachable (for the network pill).
  final ValueChanged<bool> onNetwork;

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> with TickerProviderStateMixin {
  late final Chain _chain = Chain(widget.vault.link.rpc);
  VaultState? _s;
  String? _loadError;
  Timer? _poll;
  bool _addrOpen = false;

  // Hold-to-freeze
  _Fs _fs = _Fs.idle;
  double _hold = 0;
  Offset? _finger;
  int _q = 0;
  int _wave = 0;
  String? _failMsg;
  late final AnimationController _holdCtrl = AnimationController(vsync: this, duration: Motion.hold)
    ..addListener(_onHoldTick)
    ..addStatusListener((st) {
      if (st == AnimationStatus.completed && _fs == _Fs.holding) _commit();
    });
  Ticker? _spring;

  String get _vault => widget.vault.link.vault;

  @override
  void initState() {
    super.initState();
    _refresh();
    _poll = Timer.periodic(const Duration(seconds: 5), (_) => _refresh());
  }

  @override
  void dispose() {
    _poll?.cancel();
    _spring?.dispose();
    _holdCtrl.dispose();
    _chain.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final s = await _chain.vaultState(_vault, widget.vault.key.address);
      if (!mounted) return;
      final wasFrozen = _s?.frozen;
      setState(() {
        _s = s;
        _loadError = null;
      });
      widget.onNetwork(true);
      // Someone else (the owner on the web) changed the state.
      if (wasFrozen != null && wasFrozen != s.frozen && _fs != _Fs.sending) {
        final data = VaultDataScope.of(context);
        if (s.frozen) {
          setState(() => _wave++);
          Haptics.clunk();
          data.raise(AlertEvent(AlertKind.freeze, 'Vault frozen by ${_byOwner(s) ? 'owner' : 'your phone'}',
              'The agent can no longer spend. Unfreeze on the web app.'));
        } else if (data.alerts[AlertKind.freeze] == true) {
          ToastHost.of(context)
              .show(ToastData('Vault active again', 'Unfrozen by the owner on the web app.', context.c.paid));
        }
      }
    } catch (_) {
      if (!mounted) return;
      widget.onNetwork(false);
      setState(() => _loadError = "Can't reach the network. Showing the last known state.");
    }
  }

  bool _byOwner(VaultState s) => s.frozenBy != null && s.frozenBy != widget.vault.key.address;

  // ── hold-to-freeze ──
  bool get _canHold => _s != null && !_s!.frozen && _fs != _Fs.sending;

  void _startHold(Offset local) {
    if (!_canHold) return;
    _spring?.stop();
    _q = 0;
    setState(() {
      _fs = _Fs.holding;
      _finger = local;
      _failMsg = null;
    });
    _holdCtrl.forward(from: 0);
  }

  void _onHoldTick() {
    final p = _holdCtrl.value;
    final q = (p * 4).floor();
    if (q > _q && q < 4) {
      _q = q;
      Haptics.tick();
    }
    setState(() => _hold = p);
  }

  void _endHold() {
    if (_fs != _Fs.holding) return;
    _holdCtrl.stop();
    _springBack(_Fs.idle);
  }

  void _springBack(_Fs to) {
    final from = _hold;
    setState(() {
      _fs = to;
      _finger = null;
    });
    _spring?.dispose();
    _spring = createTicker((elapsed) {
      final t = (elapsed.inMilliseconds / 320).clamp(0.0, 1.0);
      setState(() => _hold = from * (1 - Curves.easeOutCubic.transform(t)));
      if (t >= 1) _spring?.stop();
    })
      ..start();
  }

  Future<void> _commit() async {
    Haptics.tick();
    setState(() {
      _fs = _Fs.sending;
      _finger = null;
      _hold = 1;
    });
    final s = _s!;
    if (s.freezesLeft < 1) {
      return _fail('Your phone has no gas. Top it up from Settings → Mobile on the web.');
    }
    try {
      await _chain.freeze(_vault, widget.vault.key, widget.vault.link.chain.id);
      if (!mounted) return;
      Haptics.clunk();
      setState(() {
        _fs = _Fs.idle;
        _hold = 0;
        _wave++;
        _s = VaultState(
          balance: s.balance,
          frozen: true,
          remainingToday: s.remainingToday,
          maxPerPayment: s.maxPerPayment,
          maxPerDay: s.maxPerDay,
          expiry: s.expiry,
          minSellerScore: s.minSellerScore,
          guardian: s.guardian,
          frozenBy: widget.vault.key.address,
          gasBalance: s.gasBalance,
          gasPrice: s.gasPrice,
        );
      });
      ToastHost.of(context).show(ToastData('Vault frozen by your phone',
          'The agent can no longer spend. Unfreeze on the web app.', context.c.frozen, frozen: true));
      _refresh();
    } catch (e) {
      final m = e.toString();
      _fail(m.contains('AlreadyFrozen')
          ? 'The vault is already frozen.'
          : m.contains('NotOwnerOrGuardian')
              ? 'This phone is no longer the guardian. Link it again from the web app.'
              : m.contains('insufficient funds')
                  ? 'Your phone has no gas. Top it up from Settings → Mobile on the web.'
                  : "The network didn't answer. Your vault is unchanged. Hold again.");
    }
  }

  void _fail(String msg) {
    if (!mounted) return;
    Haptics.doubleBuzz();
    setState(() => _failMsg = msg);
    _springBack(_Fs.failed);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = _s;
    if (s == null) {
      return Center(
        child: _loadError == null
            ? const Spinner(size: 22)
            : Padding(padding: const EdgeInsets.all(24), child: ErrorCard(message: _loadError!)),
      );
    }
    final frozen = s.frozen;
    final p = frozen ? 1.0 : _hold;
    final bal = formatUnits(s.balance);
    final dot = bal.indexOf('.');
    final left = s.remainingToday, cap = s.maxPerDay;
    final spent = cap - left;
    final pct = cap == BigInt.zero ? 0.0 : left / cap;
    final days = s.expiry.difference(DateTime.now().toUtc());
    final expiryText = days.isNegative
        ? 'expired'
        : days.inDays >= 1
            ? '${days.inDays} d'
            : '${days.inHours} h';
    final lowGas = s.freezesLeft < 3;

    return RefreshIndicator(
      onRefresh: _refresh,
      color: c.accent,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 100),
        children: [
          if (_loadError != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Entrance(kind: Enter.rise, child: ErrorCard(message: _loadError!)),
            ),
          // Hero
          SizedBox(
            height: 260,
            child: Stack(alignment: Alignment.topCenter, children: [
              const Positioned(
                  left: 0, right: 0, top: -60, bottom: -10, child: GridBackdrop(center: Alignment(0, -.2))),
              Column(children: [
                const SizedBox(height: 6),
                SizedBox(
                  width: 200,
                  height: 200,
                  child: Stack(alignment: Alignment.center, children: [
                    Wave(size: 156, color: c.frozen, trigger: _wave == 0 ? null : _wave),
                    Latch(
                      size: 180,
                      progress: p,
                      frozen: frozen,
                      glow: true,
                      breath: !frozen && _fs == _Fs.idle && _hold == 0,
                      glowOpacity: frozen ? .28 : .22,
                    ),
                  ]),
                ),
                const SizedBox(height: 14),
                Semantics(
                  liveRegion: true,
                  child: CChip(
                    glyph: frozen ? '❄' : '●',
                    label: frozen
                        ? (s.frozenBy == null
                            ? 'Frozen'
                            : _byOwner(s)
                                ? 'Frozen by owner'
                                : 'Frozen by your phone')
                        : 'Active',
                    color: frozen ? c.frozen : c.paid,
                  ),
                ),
              ]),
            ]),
          ),
          // Balance
          Entrance(
            delay: const Duration(milliseconds: 100),
            child: Column(children: [
              const SizedBox(height: 6),
              const Eyebrow('Vault balance'),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text.rich(TextSpan(
                    style: TextStyle(
                        fontFamily: fontMono, fontSize: 44, fontWeight: FontWeight.w500, letterSpacing: -1.3, color: c.text),
                    children: [
                      TextSpan(text: bal.substring(0, dot)),
                      TextSpan(text: bal.substring(dot), style: TextStyle(color: c.text3)),
                    ],
                  )),
                  const SizedBox(width: 8),
                  Text('tUSD8', style: T.mono(c, 15).copyWith(color: c.text2)),
                ],
              ),
              TextButton(
                onPressed: () => setState(() => _addrOpen = !_addrOpen),
                style: TextButton.styleFrom(foregroundColor: c.text2, minimumSize: const Size(48, 32)),
                child: Text(_addrOpen ? _vault : 'Vault ${shortAddr(_vault)}',
                    style: const TextStyle(fontFamily: fontMono, fontSize: 13)),
              ),
            ]),
          ),
          // Today
          Entrance(
            delay: const Duration(milliseconds: 180),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: CCard(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  SizedBox(
                    width: 68,
                    height: 68,
                    child: Stack(alignment: Alignment.center, children: [
                      RingGauge(size: 68, value: pct, color: c.accent),
                      Text('${(pct * 100).round()}%', style: T.mono(c, 13).copyWith(color: c.text2)),
                    ]),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Eyebrow('Today'),
                      const SizedBox(height: 5),
                      Text.rich(TextSpan(style: TextStyle(fontSize: 16, height: 1.25, color: c.text), children: [
                        TextSpan(text: formatUnits(left), style: const TextStyle(fontFamily: fontMono, fontWeight: FontWeight.w500)),
                        const TextSpan(text: ' of '),
                        TextSpan(text: formatUnits(cap), style: const TextStyle(fontFamily: fontMono)),
                        const TextSpan(text: ' left'),
                      ])),
                      const SizedBox(height: 5),
                      Text('Spent ${formatUnits(spent)} tUSD8 · resets 00:00 UTC',
                          style: TextStyle(fontSize: 12.5, height: 1.3, color: c.text3)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 14),
          // Quick facts
          Entrance(
            delay: const Duration(milliseconds: 260),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                Expanded(child: _Fact(formatUnits(s.maxPerPayment), 'Per-payment cap')),
                const SizedBox(width: 8),
                Expanded(child: _Fact(expiryText, 'Rules expire')),
                const SizedBox(width: 8),
                Expanded(child: _Fact('${s.minSellerScore}', 'Min seller score')),
              ]),
            ),
          ),
          const SizedBox(height: 20),
          // Hold to freeze
          Entrance(
            delay: const Duration(milliseconds: 340),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(children: [
                Shake(trigger: _fs == _Fs.failed ? _failMsg : null, child: _holdButton(c, frozen, p)),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    frozen
                        ? 'Unfreeze from the web app with your wallet.'
                        : _fs == _Fs.failed
                            ? _failMsg ?? ''
                            : 'Hold for 1.5 seconds. Your phone can only freeze, never move money.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, height: 1.45, color: _fs == _Fs.failed ? c.blocked : c.text3),
                  ),
                ),
              ]),
            ),
          ),
          // Phone gas
          Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: c.border))),
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(color: lowGas ? c.refunded : c.text3, shape: BoxShape.circle)),
                const SizedBox(width: 8),
                Text('Phone gas ${formatUnits(s.gasBalance, decimals: 18, places: 4)} tQDAY',
                    style: TextStyle(fontFamily: fontMono, fontSize: 12.5, color: lowGas ? c.refunded : c.text3)),
              ]),
              const SizedBox(height: 4),
              Text(
                lowGas
                    ? 'Not enough for 3 freezes. Top up from Settings → Mobile on the web.'
                    : 'Enough for about ${s.freezesLeft > 99 ? '99+' : s.freezesLeft} freezes.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, height: 1.3, color: lowGas ? c.refunded : c.text3),
              ),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _holdButton(CustosColors c, bool frozen, double p) {
    final label = frozen
        ? 'FROZEN ✓'
        : switch (_fs) {
            _Fs.sending => 'SENDING…',
            _Fs.failed => 'FAILED: TRY AGAIN',
            _Fs.holding => 'KEEP HOLDING',
            _Fs.idle => 'HOLD TO FREEZE',
          };
    final border = _fs == _Fs.failed
        ? c.blocked
        : (_fs == _Fs.holding || _fs == _Fs.sending)
            ? c.frozen
            : c.border2;
    return Semantics(
      button: true,
      enabled: !frozen,
      label: frozen ? 'Vault frozen. Unfreeze from the web app.' : 'Hold to freeze the vault',
      child: AnimatedOpacity(
        opacity: frozen ? .55 : 1,
        duration: Motion.normal,
        child: Listener(
          onPointerDown: (e) => _startHold(e.localPosition),
          onPointerUp: (_) => _endHold(),
          onPointerCancel: (_) => _endHold(),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: double.infinity,
            height: 72,
            decoration: BoxDecoration(
              color: c.surface2,
              borderRadius: BorderRadius.circular(36),
              border: Border.all(color: border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(alignment: Alignment.center, children: [
              // Ice-blue fill grows with the hold.
              Positioned.fill(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: p.clamp(0, 1),
                    heightFactor: 1,
                    child: Container(color: CustosColors.tint(c.frozen, 22)),
                  ),
                ),
              ),
              if (_finger != null && _fs == _Fs.holding)
                Positioned(
                  left: _finger!.dx - 32,
                  top: _finger!.dy - 32,
                  child: IgnorePointer(
                    child: SizedBox(
                      width: 64,
                      height: 64,
                      child: CustomPaint(painter: _FingerRing(_hold, c.frozen, c.border2)),
                    ),
                  ),
                ),
              Row(mainAxisSize: MainAxisSize.min, children: [
                if (_fs == _Fs.sending) ...[
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: c.frozen, backgroundColor: c.border2),
                  ),
                  const SizedBox(width: 10),
                ],
                Text(label,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 2.2,
                        color: _fs == _Fs.failed
                            ? c.blocked
                            : frozen
                                ? c.frozen
                                : c.text)),
              ]),
              Positioned(
                bottom: 9,
                child: Row(children: [
                  for (var i = 0; i < 4; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      margin: const EdgeInsets.symmetric(horizontal: 2.5),
                      width: 14,
                      height: 3,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(2),
                        color: (frozen || p >= (i + 1) / 4 - .001) && (_fs != _Fs.idle || frozen)
                            ? c.frozen
                            : c.border2,
                      ),
                    ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.value, this.label);
  final String value, label;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: c.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: T.mono(c, 16)),
        const SizedBox(height: 6),
        Text(label, style: TextStyle(fontSize: 11.5, height: 1.25, color: c.text3)),
      ]),
    );
  }
}

/// The ring that draws round your finger while holding.
class _FingerRing extends CustomPainter {
  _FingerRing(this.p, this.color, this.track);
  final double p;
  final Color color, track;

  @override
  void paint(Canvas canvas, Size size) {
    const sw = 6.0;
    final r = size.width / 2 - sw / 2 - 1;
    final o = size.center(Offset.zero);
    canvas.drawCircle(o, r,
        Paint()
          ..color = track
          ..style = PaintingStyle.stroke
          ..strokeWidth = sw);
    canvas.drawArc(Rect.fromCircle(center: o, radius: r), -1.5708, 6.2832 * p, false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = sw
          ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(_FingerRing o) => o.p != p;
}
