import 'dart:async';

import 'package:flutter/material.dart';

import '../../common/widgets.dart';
import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/order.dart';
import '../../models/snapshot.dart';
import '../../routing/app_scope.dart';
import '../admin_logic.dart';

/// Live order board (Orders()). On the web the five lanes sit side by side; on a phone they are stacked
/// top to bottom — New → Cooking → Ready → Out → Delivered today — with chips to jump to a single lane.
class AdminOrdersScreen extends StatefulWidget {
  const AdminOrdersScreen({super.key});
  @override
  State<AdminOrdersScreen> createState() => _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends State<AdminOrdersScreen> {
  /// null = all lanes.
  String? _lane;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Keeps "x min ago" and the 5-minute "new" highlight current between live updates.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context);
    final db = repo.db;
    final lanes = [for (final l in kLanes) (l, laneOrders(db, l.$1))];
    final shown = _lane == null ? lanes : lanes.where((x) => x.$1.$1 == _lane).toList();

    return RefreshIndicator(
      onRefresh: () => repo.refresh().catchError((_) {}),
      child: CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: SizedBox(
            height: 54,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              children: [
                _LaneChip(label: 'All · ${liveOrders(db).length} live', on: _lane == null, onTap: () => setState(() => _lane = null)),
                for (final (l, list) in lanes)
                  _LaneChip(label: '${l.$3} ${l.$2} · ${list.length}', on: _lane == l.$1, onTap: () => setState(() => _lane = _lane == l.$1 ? null : l.$1)),
              ],
            ),
          ),
        ),
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Text('Orders flow top → bottom. Allergies, customizations and special requests from checkout show on each card. '
                'Partners see “Cooking” and “Ready” orders as delivery requests.', style: FP.tiny),
          ),
        ),
        for (final (l, list) in shown) ...[
          SliverToBoxAdapter(child: _LaneHeader(emoji: l.$3, label: l.$2, count: list.length)),
          if (list.isEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: FpCard(color: FP.creamSoft, padding: EdgeInsets.symmetric(vertical: 18), child: Center(child: Text('Nothing here', style: FP.small))),
              ),
            )
          else
            SliverList.builder(
              itemCount: list.length,
              itemBuilder: (_, i) => Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: OrderCard(o: list[i])),
            ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 30)),
      ]),
    );
  }
}

class _LaneChip extends StatelessWidget {
  const _LaneChip({required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(right: 8), child: FpChip(label, on: on, onTap: onTap));
}

/// Lane title with its count (.lane-h).
class _LaneHeader extends StatelessWidget {
  const _LaneHeader({required this.emoji, required this.label, required this.count});
  final String emoji, label;
  final int count;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 16, 10),
        child: Row(children: [
          Expanded(child: Text('$emoji  $label', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: FP.line)),
            child: Text('$count', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
          ),
        ]),
      );
}

/// One order on the board (.ocard): customer & pet, items, kitchen notes, total, partner and the next action.
class OrderCard extends StatelessWidget {
  const OrderCard({super.key, required this.o});
  final Order o;

  @override
  Widget build(BuildContext context) {
    final db = AppScope.of(context).db;
    final r = o.riderId == null ? null : db.rider(o.riderId!);
    final isNew = o.status == 'placed' && DateTime.now().millisecondsSinceEpoch - o.createdAt < 5 * 60000;
    final delivered = o.status == 'delivered';
    final pet = petLabel(o);

    return FpCard(
      padding: const EdgeInsets.all(14),
      border: isNew ? const BorderSide(color: FP.mustard, width: 2) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('#${o.id}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
          if (isNew) ...[const SizedBox(width: 8), const FpBadge('New', tone: Tone.mustard)],
          const Spacer(),
          Text(timeAgo(o.createdAt), style: FP.tiny.copyWith(color: FP.inkFaint)),
        ]),
        const SizedBox(height: 2),
        Text([o.customerName, if (pet.isNotEmpty) pet].join(' · '), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
        Text('${o.address.area} · ${o.address.km} km · ${o.slot}', style: FP.tiny),
        const SizedBox(height: 8),
        for (final i in o.items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(children: [
              VMark(i.diet),
              const SizedBox(width: 6),
              Expanded(
                child: Text.rich(TextSpan(style: const TextStyle(fontSize: 13, color: FP.inkSoft), children: [
                  TextSpan(text: i.name),
                  TextSpan(text: '  ${i.portion}', style: const TextStyle(color: FP.inkFaint)),
                ])),
              ),
              Text('×${i.qty}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            ]),
          ),
        if (!delivered)
          for (final (t, danger) in kitchenNotes(o))
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: danger ? FP.dangerSoft : FP.creamSoft,
                border: danger ? null : Border.all(color: FP.line),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(t, style: TextStyle(fontSize: danger ? 12 : 12.5, fontWeight: danger ? FontWeight.w800 : FontWeight.w700, color: danger ? FP.danger : FP.ink)),
            ),
        const SizedBox(height: 8),
        Row(children: [
          Text(money(o.total), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
          if (o.freeMeal > 0) ...[const SizedBox(width: 6), const FpBadge('🎁 free meal', tone: Tone.mustard)],
          const SizedBox(width: 8),
          Expanded(child: Text(o.payment, textAlign: TextAlign.right, style: FP.tiny.copyWith(color: FP.inkFaint))),
        ]),
        if (!delivered) ...[
          const SizedBox(height: 10),
          if (o.status == 'out')
            Text.rich(TextSpan(style: const TextStyle(fontSize: 13), children: [
              const TextSpan(text: '🛵 '),
              TextSpan(text: r?.name ?? '—', style: FP.bold),
              TextSpan(text: ' · OTP ${o.otp ?? '—'}'),
            ]))
          else
            _AssignButton(o: o, rider: r, db: db),
        ] else if (r != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('by ${r.name} · ${fmtTime(o.lastAt)}', style: FP.tiny.copyWith(color: FP.inkFaint)),
          ),
        if (o.status == 'ready' && r != null)
          Padding(padding: const EdgeInsets.only(top: 6), child: Text('Waiting for ${r.name.split(' ').first} to pick up', style: FP.tiny.copyWith(color: FP.inkFaint))),
        if (o.status == 'ready' && r == null)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('Broadcasting to online partners…', style: TextStyle(fontSize: 11.5, color: FP.mustardDeep, fontWeight: FontWeight.w800)),
          ),
        if (o.status == 'placed')
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(children: [
              Expanded(child: FilledButton(onPressed: () => _advance(context), child: const Text('Accept & cook'))),
              const SizedBox(width: 8),
              OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: FP.danger, side: const BorderSide(color: FP.danger, width: 1.5)),
                onPressed: () => _reject(context),
                child: const Text('Reject'),
              ),
            ]),
          ),
        if (o.status == 'cooking')
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: SizedBox(width: double.infinity, child: FilledButton(onPressed: () => _advance(context), child: const Text('Mark packed'))),
          ),
      ]),
    );
  }

  Future<void> _advance(BuildContext context) async {
    final s = await runAction(context, () => AppScope.admin(context).advance(o.id));
    if (s != null && context.mounted) toast(context, s == 'cooking' ? '#${o.id} accepted — cooking started' : '#${o.id} packed & ready for pickup');
  }

  Future<void> _reject(BuildContext context) async {
    if (!await confirmDialog(context, 'Reject this order? The customer will be refunded.', yes: 'Reject')) return;
    if (!context.mounted) return;
    final ok = await runAction(context, () async {
      await AppScope.admin(context).setOrderStatus(o.id, 'cancelled');
      return true;
    });
    if (ok == true && context.mounted) toast(context, 'Order rejected');
  }
}

/// "Assign partner…" (the select on each card) as a bottom sheet listing partners with online / busy state.
class _AssignButton extends StatelessWidget {
  const _AssignButton({required this.o, required this.rider, required this.db});
  final Order o;
  final Rider? rider;
  final Snapshot db;

  @override
  Widget build(BuildContext context) => OutlinedButton(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(42), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
        onPressed: () => _pick(context),
        child: Row(children: [
          const Icon(Icons.two_wheeler_outlined, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(rider == null ? 'Assign partner…' : rider!.name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13))),
          const Icon(Icons.expand_more, size: 18),
        ]),
      );

  Future<void> _pick(BuildContext context) async {
    final riders = db.riders.where((r) => r.status != 'deleted').toList();
    // '' = unassign
    final picked = await showFpSheet<String>(context, (c, _) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Assign #${o.id}', style: FP.display(22)),
        const SizedBox(height: 4),
        Text('${o.address.area} · ${o.address.km} km · ${o.slot}', style: FP.small),
        const SizedBox(height: 12),
        if (o.riderId != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.person_off_outlined, color: FP.danger),
            title: const Text('Unassign', style: TextStyle(fontWeight: FontWeight.w800, color: FP.danger)),
            onTap: () => Navigator.pop(c, ''),
          ),
        for (final r in riders)
          Builder(builder: (_) {
            final busy = riderBusy(db, r.id, exceptOrder: o.id);
            final disabled = busy && o.riderId != r.id;
            return ListTile(
              contentPadding: EdgeInsets.zero,
              enabled: !disabled,
              leading: Avatar(initial(r.name), size: 36, bg: r.online ? FP.pine : FP.inkFaint),
              title: Text(r.name, style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text([r.online ? 'online' : 'offline', if (busy) 'busy', if (r.status != 'approved') r.status].join(' · ')),
              trailing: o.riderId == r.id ? const Icon(Icons.check_circle, color: FP.pine) : null,
              onTap: () => Navigator.pop(c, r.id),
            );
          }),
        if (riders.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('No delivery partners yet.', style: FP.small)),
      ]);
    });
    if (picked == null || !context.mounted) return;
    final id = picked.isEmpty ? null : picked;
    if (id == o.riderId) return;
    final ok = await runAction(context, () async {
      await AppScope.admin(context).assignRider(o.id, id);
      return true;
    });
    if (ok == true && context.mounted) toast(context, id != null ? 'Assigned to ${db.rider(id)?.name ?? 'partner'}' : 'Partner unassigned');
  }
}
