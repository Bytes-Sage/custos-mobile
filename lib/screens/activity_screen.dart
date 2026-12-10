import 'package:material_ui/material_ui.dart';

import '../chain.dart' show formatUnits;
import '../data/agent_api.dart';
import '../data/indexer.dart';
import '../data/vault_data.dart';
import '../theme/motion.dart';
import '../theme/tokens.dart';
import '../theme/widgets.dart';
import 'common.dart';

/// Activity: escrows from the chain + blocked attempts reported by the agent.
class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

enum _Filter { all, held, paid, refunded, blocked }

class _Row {
  _Row.escrow(this.escrow) : blocked = null, time = escrow!.lastAt ?? escrow.openedAt;
  _Row.blocked(this.blocked) : escrow = null, time = blocked!.time;
  final EscrowItem? escrow;
  final BlockedAttempt? blocked;
  final DateTime? time;
}

class _ActivityScreenState extends State<ActivityScreen> {
  _Filter _f = _Filter.all;
  final _seen = <String>{};

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final d = VaultDataScope.of(context);
    final rows = <_Row>[
      for (final e in d.index.escrowList) _Row.escrow(e),
      for (final b in d.blocked) _Row.blocked(b),
    ]..sort((a, b) => (b.time ?? DateTime(3000)).compareTo(a.time ?? DateTime(3000)));
    final shown = rows.where((r) => switch (_f) {
          _Filter.all => true,
          _Filter.held => r.escrow != null &&
              (r.escrow!.status == EscrowStatus.held || r.escrow!.status == EscrowStatus.delivered),
          _Filter.paid => r.escrow?.status == EscrowStatus.paid,
          _Filter.refunded => r.escrow?.status == EscrowStatus.refunded,
          _Filter.blocked => r.blocked != null,
        }).toList();

    return RefreshIndicator(
      onRefresh: d.refresh,
      color: c.accent,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 100), children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(child: Text('Activity', style: T.h1(c).copyWith(fontSize: 28))),
            LiveDot(on: d.chainOnline),
            const SizedBox(width: 6),
            Text(d.chainOnline ? 'Live' : 'Offline',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.text2)),
          ]),
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(children: [
            for (final f in _Filter.values) ...[
              FilterPill(
                label: switch (f) {
                  _Filter.all => 'All',
                  _Filter.held => 'Held',
                  _Filter.paid => 'Paid',
                  _Filter.refunded => 'Refunded',
                  _Filter.blocked => 'Blocked',
                },
                on: _f == f,
                onTap: () => setState(() => _f = f),
              ),
              const SizedBox(width: 6),
            ],
          ]),
        ),
        const SizedBox(height: 14),
        if (!d.index.ready && rows.isEmpty)
          _Loading(progress: d.index.progress)
        else if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Text(_f == _Filter.blocked && !d.agentOnline ? 'Blocked attempts come from the agent, which is offline.' : 'Nothing here yet.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: c.text3)),
          )
        else
          for (final (i, r) in shown.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _buildRow(context, d, r, i),
            ),
      ]),
    );
  }

  Widget _buildRow(BuildContext context, VaultData d, _Row r, int i) {
    final key = r.escrow != null ? 'e${r.escrow!.id}' : 'b${r.blocked!.id}';
    final isNew = _seen.isNotEmpty && !_seen.contains(key);
    _seen.add(key);
    final row = r.escrow != null ? _EscrowRow(item: r.escrow!, data: d) : _BlockedRow(item: r.blocked!, data: d);
    // New rows slide in from the top; blocked ones shake once.
    if (isNew) {
      return Entrance(
        kind: Enter.rise,
        child: r.blocked != null ? Shake(trigger: key, child: row) : row,
      );
    }
    return Entrance(kind: Enter.rise, delay: Motion.stagger * i.clamp(0, 8), child: row);
  }
}

class _Loading extends StatelessWidget {
  const _Loading({required this.progress});
  final double progress;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(children: [
        const Spinner(size: 20),
        const SizedBox(height: 12),
        Text('Reading your vault\'s history from the chain… ${(progress * 100).round()}%',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: c.text3)),
      ]),
    );
  }
}

class _EscrowRow extends StatelessWidget {
  const _EscrowRow({required this.item, required this.data});
  final EscrowItem item;
  final VaultData data;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final st = statusStyle(c, item.status);
    return RowCard(
      onTap: () => showEscrowSheet(context, item, data),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          SmallChip(glyph: st.glyph, label: st.label, color: st.color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(data.nameOf(item.seller),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.text)),
          ),
          Amount(item.amount),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: Text(shortAddr(item.seller.eip55With0x), style: T.mono(c, 12).copyWith(color: c.text3, fontWeight: FontWeight.w400))),
          Text(timeAgo(item.lastAt), style: TextStyle(fontSize: 12, color: c.text3)),
        ]),
        if (item.status == EscrowStatus.refunded) ...[
          const SizedBox(height: 8),
          Text.rich(TextSpan(style: TextStyle(fontSize: 12.5, height: 1.4, color: c.text2), children: [
            TextSpan(text: 'Refunded', style: TextStyle(color: st.color, fontWeight: FontWeight.w500)),
            TextSpan(text: item.rejected ? ' · the agent rejected the data' : ' · no data arrived in time'),
          ])),
        ],
      ]),
    );
  }
}

class _BlockedRow extends StatelessWidget {
  const _BlockedRow({required this.item, required this.data});
  final BlockedAttempt item;
  final VaultData data;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final name = data.nameOfHex(item.seller) ?? (item.seller == null ? 'Unknown seller' : shortAddr(item.seller!));
    return RowCard(
      borderColor: CustosColors.tint(c.blocked, 40),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          SmallChip(glyph: '⊘', label: 'Blocked', color: c.blocked),
          const SizedBox(width: 10),
          Expanded(
            child: Text(name,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.text)),
          ),
          if (item.amount != null) Amount(item.amount!),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: Text('Reported by agent', style: TextStyle(fontSize: 12, color: c.text3))),
          Text(timeAgo(item.time), style: TextStyle(fontSize: 12, color: c.text3)),
        ]),
        const SizedBox(height: 8),
        Text.rich(TextSpan(style: TextStyle(fontSize: 12.5, height: 1.4, color: c.text2), children: [
          TextSpan(text: 'Blocked', style: TextStyle(color: c.blocked, fontWeight: FontWeight.w500)),
          TextSpan(text: ' · ${item.reason}'),
        ])),
      ]),
    );
  }
}

/// Bottom sheet: the escrow's timeline with explorer links.
void showEscrowSheet(BuildContext context, EscrowItem item, VaultData data) {
  final c = context.c;
  final st = statusStyle(c, item.status);
  final explorer = data.vault.link.chain.explorer;
  showCustosSheet(
    context,
    Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        SmallChip(glyph: st.glyph, label: st.label, color: st.color),
        const Spacer(),
        Text('Escrow #${item.id}', style: T.mono(c, 12).copyWith(color: c.text3)),
      ]),
      const SizedBox(height: 14),
      Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Amount(item.amount, size: 32),
        const SizedBox(width: 8),
        Text('tUSD8', style: T.mono(c, 14).copyWith(color: c.text2)),
      ]),
      const SizedBox(height: 4),
      Text('to ${data.nameOf(item.seller)} · ${shortAddr(item.seller.eip55With0x)}', style: T.body(c).copyWith(fontSize: 14)),
      const SizedBox(height: 20),
      const Eyebrow('Timeline (from the chain)'),
      const SizedBox(height: 12),
      for (final (i, s) in item.steps.indexed)
        Entrance(
          delay: Motion.stagger * i,
          child: TimelineTile(
            label: s.label,
            time: s.time,
            last: i == item.steps.length - 1 && (item.status == EscrowStatus.paid || item.status == EscrowStatus.refunded),
            color: i == item.steps.length - 1 ? st.color : c.text3,
            link: explorer.isEmpty ? null : '$explorer/tx/${s.tx}',
            tx: s.tx,
          ),
        ),
      if (item.status == EscrowStatus.held)
        TimelineTile(
          label: 'Waiting for delivery · refund after ${fmtTime(item.deliverBy.toLocal())}',
          time: null,
          last: true,
          color: c.text3,
          pending: true,
        ),
    ]),
  );
}

String fmtTime(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// Re-exported for the shell.
String formatAmount(BigInt v) => formatUnits(v);
