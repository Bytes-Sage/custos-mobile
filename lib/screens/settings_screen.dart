import 'package:material_ui/material_ui.dart';

import '../data/vault_data.dart';
import '../guardian_key.dart';
import '../linked_vault.dart';
import '../theme/tokens.dart';
import '../theme/widgets.dart';
import '../widgets/latch.dart';

/// Settings: theme picker, linked vault details, guardian address, unlink.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.vault,
    required this.data,
    required this.theme,
    required this.onTheme,
    required this.onUnlinked,
  });
  final LinkedVault vault;
  final VaultData data;
  final CustosTheme theme;
  final ValueChanged<CustosTheme> onTheme;
  final VoidCallback onUnlinked;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late CustosTheme _theme = widget.theme;

  Future<void> _askUnlink() async {
    final c = context.c;
    final yes = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Unlink this phone?', style: T.h2(c)),
              const SizedBox(height: 8),
              Text(
                'This deletes the guardian key from this phone. The vault is not changed. '
                'Also remove the phone on the web app (Settings → Mobile → Unlink phone).',
                style: T.body(c),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 56,
                child: TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  style: TextButton.styleFrom(
                    backgroundColor: c.blocked,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('Unlink', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                ),
              ),
              const SizedBox(height: 10),
              GhostButton(label: 'Cancel', onPressed: () => Navigator.pop(ctx, false)),
            ],
          ),
        ),
      ),
    );
    if (yes == true) {
      await forgetPhone();
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
      widget.onUnlinked();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final v = widget.vault;
    final guardian = v.key.address.eip55With0x;
    Widget row(String k, String val) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(k, style: TextStyle(fontSize: 14, color: c.text2)),
          ),
          Text(val, style: T.mono(c, 13)),
        ],
      ),
    );
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 56,
              child: Row(
                children: [
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'Back',
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.arrow_back_rounded, color: c.text),
                  ),
                  Text(
                    'Settings',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: c.text),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  const Eyebrow('Theme'),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (final t in CustosTheme.values) ...[
                        Expanded(
                          child: _ThemeCard(
                            t: t,
                            on: t == _theme,
                            onTap: () {
                              setState(() => _theme = t);
                              widget.onTheme(t);
                            },
                          ),
                        ),
                        if (t != CustosTheme.values.last) const SizedBox(width: 10),
                      ],
                    ],
                  ),
                  const SizedBox(height: 24),
                  const Eyebrow('Linked vault'),
                  const SizedBox(height: 6),
                  CCard(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    child: Column(
                      children: [
                        row('Network', '${v.link.chain.name} · ${v.link.chain.id}'),
                        Divider(color: c.border),
                        row('Vault', shortAddr(v.link.vault)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Eyebrow('Alerts'),
                  const SizedBox(height: 6),
                  ListenableBuilder(
                    listenable: widget.data,
                    builder: (context, _) => CCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      child: Material(
                        type: MaterialType.transparency,
                        child: Column(
                          children: [
                            for (final (i, (k, t, sub)) in [
                              (AlertKind.freeze, 'Vault frozen', 'By your phone or the owner'),
                              (AlertKind.refund, 'Refunds', 'A seller failed to deliver'),
                              (AlertKind.cutOff, 'Seller cut off', 'Score fell below your minimum'),
                              (AlertKind.blocked, 'Blocked payments', 'Reported by agent'),
                            ].indexed) ...[
                              if (i > 0) Divider(color: c.border),
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                value: widget.data.alerts[k] ?? true,
                                onChanged: (v) => widget.data.setAlert(k, v),
                                activeThumbColor: c.accentInk,
                                activeTrackColor: c.accent,
                                title: Text(t, style: TextStyle(fontSize: 14.5, color: c.text)),
                                subtitle: Text(sub, style: T.small(c).copyWith(fontSize: 12)),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('Alerts show while the app is open. Background alerts are not built yet.', style: T.small(c)),
                  const SizedBox(height: 24),
                  const Eyebrow('This phone (guardian)'),
                  const SizedBox(height: 10),
                  CopyRow(value: guardian, display: shortAddr(guardian)),
                  const SizedBox(height: 8),
                  Text('This key can only freeze the vault. It never leaves this phone.', style: T.small(c)),
                  const SizedBox(height: 28),
                  GhostButton(label: 'Unlink this phone', onPressed: _askUnlink),
                  const SizedBox(height: 28),
                  const Eyebrow('Known limits'),
                  const SizedBox(height: 8),
                  Text(
                    '• A stolen phone can re-freeze until the owner removes it. It can never move money.\n'
                    '• With no tQDAY for gas, freeze fails. The app warns early.\n'
                    '• Agent-reported items can\'t be checked on-chain.',
                    style: T.small(c).copyWith(height: 1.6),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeCard extends StatelessWidget {
  const _ThemeCard({required this.t, required this.on, required this.onTap});
  final CustosTheme t;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final th = CustosColors.of(t);
    return Semantics(
      selected: on,
      button: true,
      label: '${th.name} theme',
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: Motion.fast,
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            color: th.bg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: on ? th.accent : th.border2, width: on ? 2 : 1),
          ),
          child: Column(
            children: [
              Latch(size: 44, color: th.accent, cutColor: th.bg),
              const SizedBox(height: 10),
              Text(
                th.name,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: th.text),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
