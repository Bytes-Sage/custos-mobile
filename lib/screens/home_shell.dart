import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import 'dart:async';

import '../data/vault_data.dart';
import '../linked_vault.dart';
import '../theme/motion.dart';
import '../theme/tokens.dart';
import '../widgets/latch.dart';
import '../theme/motion.dart' show Entrance, Enter;
import '../widgets/toast.dart';
import 'activity_screen.dart';
import 'rules_screen.dart';
import 'sellers_screen.dart';
import 'settings_screen.dart';
import 'vault_screen.dart';

/// Main app: top bar (brand latch, network pill, settings avatar), the tab
/// content, and the floating pill nav: Vault · Activity · Sellers · Rules.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.vault, required this.theme, required this.onTheme, required this.onUnlinked});
  final LinkedVault vault;
  final CustosTheme theme;
  final ValueChanged<CustosTheme> onTheme;
  final VoidCallback onUnlinked;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  bool _online = true;
  late final VaultData _data = VaultData(widget.vault);
  final _toasts = GlobalKey<ToastHostState>();
  StreamSubscription<AlertEvent>? _alerts;

  @override
  void initState() {
    super.initState();
    _alerts = _data.alertStream.stream.listen((a) {
      if (!mounted) return;
      final c = context.c;
      final col = switch (a.kind) {
        AlertKind.freeze => c.frozen,
        AlertKind.refund => c.refunded,
        AlertKind.cutOff => c.blocked,
        AlertKind.blocked => c.blocked,
      };
      _toasts.currentState?.show(ToastData(a.title, a.sub, col, frozen: a.kind == AlertKind.freeze));
    });
  }

  @override
  void dispose() {
    _alerts?.cancel();
    _data.dispose();
    super.dispose();
  }

  void _openSettings() => Navigator.of(context).push(PageRouteBuilder(
        transitionDuration: Motion.normal,
        reverseTransitionDuration: Motion.fast,
        pageBuilder: (_, _, _) => SettingsScreen(
          vault: widget.vault,
          data: _data,
          theme: widget.theme,
          onTheme: widget.onTheme,
          onUnlinked: widget.onUnlinked,
        ),
        transitionsBuilder: (_, a, _, child) {
          final t = CurvedAnimation(parent: a, curve: Motion.easeOut);
          return FadeTransition(
            opacity: t,
            child: SlideTransition(position: Tween(begin: const Offset(.07, 0), end: Offset.zero).animate(t), child: child),
          );
        },
      ));

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: VaultDataScope(
          data: _data,
          child: ToastHost(
          key: _toasts,
          bottom: 92 + MediaQuery.of(context).padding.bottom,
          child: Stack(children: [
            Column(children: [
              // Top bar
              SizedBox(
                height: 56,
                child: Padding(
                  padding: const EdgeInsets.only(left: 20, right: 14),
                  child: Row(children: [
                    const Latch(size: 22, strokeWidth: 11),
                    const SizedBox(width: 8),
                    Text('Custos', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -.16, color: c.text)),
                    const Spacer(),
                    Container(
                      height: 28,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14), border: Border.all(color: c.border)),
                      child: Row(children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(color: _online ? c.paid : c.refunded, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 6),
                        Text(widget.vault.link.chain.name, style: T.mono(c, 11).copyWith(color: c.text2)),
                      ]),
                    ),
                    IconButton(
                      tooltip: 'Settings',
                      onPressed: _openSettings,
                      icon: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                            color: c.surface2, shape: BoxShape.circle, border: Border.all(color: c.border2)),
                        child: Icon(Icons.tune_rounded, size: 17, color: c.text),
                      ),
                    ),
                  ]),
                ),
              ),
              // "Agent offline" note: chain data still shows (Vault + Activity).
              ListenableBuilder(
                listenable: _data,
                builder: (context, _) => AnimatedSize(
                  duration: Motion.normal,
                  curve: Motion.easeOut,
                  child: !_data.agentOnline && (_tab == 0 || _tab == 1)
                      ? Entrance(kind: Enter.rise, child: _OfflineBanner())
                      : const SizedBox(width: double.infinity),
                ),
              ),
              Expanded(
                child: IndexedStack(index: _tab, children: [
                  VaultScreen(vault: widget.vault, onNetwork: (on) {
                    if (on != _online) setState(() => _online = on);
                  }),
                  const ActivityScreen(),
                  const SellersScreen(),
                  const RulesScreen(),
                ]),
              ),
            ]),
            // Floating pill nav
            Positioned(
              left: 14,
              right: 14,
              bottom: 12 + MediaQuery.of(context).padding.bottom,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(33),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: Container(
                    height: 66,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: c.surface.withValues(alpha: .86),
                      borderRadius: BorderRadius.circular(33),
                      border: Border.all(color: c.border2),
                    ),
                    child: Row(children: [
                      for (final (i, label, icon) in [
                        (0, 'Vault', null),
                        (1, 'Activity', Icons.notes_rounded),
                        (2, 'Sellers', Icons.person_outline_rounded),
                        (3, 'Rules', Icons.description_outlined),
                      ])
                        Expanded(child: _NavItem(
                          label: label,
                          icon: icon,
                          on: _tab == i,
                          onTap: () => setState(() => _tab = i),
                        )),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        ),
        ),
      ),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Color.alphaBlend(CustosColors.tint(c.refunded, 12), c.surface),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: CustosColors.tint(c.refunded, 35)),
      ),
      child: Text.rich(TextSpan(style: TextStyle(fontSize: 13, height: 1.35, color: c.text2), children: [
        TextSpan(text: 'Agent offline. ', style: TextStyle(color: c.refunded, fontWeight: FontWeight.w600)),
        const TextSpan(text: 'Chain data still shows.'),
      ])),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.label, required this.icon, required this.on, required this.onTap});
  final String label;
  final IconData? icon;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final col = on ? c.accent : c.text2;
    return Semantics(
      selected: on,
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: Motion.fast,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: on ? CustosColors.tint(c.accent, 15) : Colors.transparent,
            borderRadius: BorderRadius.circular(27),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            icon == null ? Latch(size: 22, strokeWidth: 11, color: col, cutColor: Colors.transparent) : Icon(icon, size: 22, color: col),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: col)),
          ]),
        ),
      ),
    );
  }
}
