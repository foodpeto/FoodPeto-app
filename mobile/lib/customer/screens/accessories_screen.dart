import 'dart:math';

import 'package:flutter/material.dart';

import '../../common/widgets.dart';
import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/customer.dart';
import '../../models/snapshot.dart';
import '../../routing/app_scope.dart';
import '../customer_controller.dart';
import '../widgets.dart';

/// One item and the sellers who stock it.
typedef _Item = ({String name, List<AccessorySeller> sellers});

/// Every item stocked by sellers the team marked "Show in app", in the admin form's order (web: accessoryItems()).
List<_Item> _items(Snapshot db) {
  final by = <String, List<AccessorySeller>>{};
  for (final v in db.accessories) {
    for (final it in v.items) {
      final list = by.putIfAbsent(it, () => []);
      if (!list.contains(v)) list.add(v);
    }
  }
  final order = kAccessoryEmoji.keys.toList();
  int rank(String n) => order.contains(n) ? order.indexOf(n) : 99;
  return [for (final e in by.entries) (name: e.key, sellers: e.value)]..sort((a, b) => rank(a.name) != rank(b.name) ? rank(a.name) - rank(b.name) : a.name.compareTo(b.name));
}

/// Pet accessories (#/accessories): items from partner sellers; customers send a buy request.
class AccessoriesScreen extends StatelessWidget {
  const AccessoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final db = AppScope.of(context).db;
    final c = CustomerScope.of(context);
    final p = c.pet(db.customers.first);
    final items = _items(db);
    final reqs = db.serviceRequests.where((r) => r.kind == 'accessory').toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return Scaffold(
      body: ListView(padding: EdgeInsets.zero, children: [
        GreenHeader(
          back: 'Home',
          eyebrow: 'Pet accessories',
          title: 'Treat ${p?.name ?? 'your pet'} to something new',
          subtitle: "From FoodPeto's partner sellers. Pick an item and we'll call you to confirm the price and delivery.",
        ),
        if (reqs.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SectionHeader(title: 'Your requests', size: 19),
              for (final r in reqs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: FpCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text('${r.item} × ${r.qty}${r.price > 0 ? ' · ${money(r.price * r.qty)}' : ''}', style: FP.bold)),
                        FpBadge((kAccessoryRequestStatus[r.status] ?? kAccessoryRequestStatus['new']!).$1, tone: (kAccessoryRequestStatus[r.status] ?? kAccessoryRequestStatus['new']!).$2),
                      ]),
                      Text('${r.partnerName} · for ${r.petName} · ${fmtDate(r.createdAt)}', style: FP.small),
                    ]),
                  ),
                ),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SectionHeader(title: 'Shop by item', size: 19),
            if (items.isEmpty) const FpCard(child: EmptyState(emoji: '🧸', text: 'Pet accessories are coming soon to your area.')),
            for (final it in items) Padding(padding: const EdgeInsets.only(bottom: 10), child: _ItemRow(it)),
          ]),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 30),
          child: Text("Accessories are supplied by partner sellers. We'll confirm the final price and delivery before you pay.",
              textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: FP.inkFaint)),
        ),
        const SignOff('Happy paws. 🐾'),
      ]),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow(this.it);
  final _Item it;
  @override
  Widget build(BuildContext context) {
    final prices = it.sellers.map((v) => v.priceOf(it.name)).where((f) => f > 0).toList();
    final n = it.sellers.length;
    return FpCard(
      onTap: () => _buySheet(context, it.name),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(children: [
        Avatar(kAccessoryEmoji[it.name] ?? '🛍️', size: 48, bg: FP.mustardSoft, fontSize: 24),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(it.name, style: FP.bold),
            Text('$n seller${n == 1 ? '' : 's'}${prices.isNotEmpty ? ' · ${n > 1 ? 'from ' : ''}${money(prices.reduce(min))}' : ''}', style: FP.small),
          ]),
        ),
        FilledButton(onPressed: () => _buySheet(context, it.name), child: const Text('Buy')),
      ]),
    );
  }
}

/// Buy request (web: accessorySheet()).
Future<void> _buySheet(BuildContext context, String item) async {
  final db = AppScope.read(context).db;
  final it = _items(db).where((x) => x.name == item).firstOrNull;
  if (it == null) return;
  final c = CustomerScope.read(context);
  final me = db.customers.first;
  var petId = (c.pet(me) ?? me.pets.first).id;
  var sellerId = it.sellers.first.id;
  var qty = 1;
  final msg = TextEditingController();
  const label = TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: FP.inkSoft);
  return showFpSheet(context, (ctx, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('${kAccessoryEmoji[item] ?? '🛍️'} Buy ${item.toLowerCase()}', style: FP.display(20)),
        const SizedBox(height: 2),
        Text('The FoodPeto team will call you on +91 ${me.phone} to confirm price and delivery.', style: FP.small),
        const SizedBox(height: 12),
        const Text('Seller', style: label),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final v in it.sellers)
            FpChip('${v.name}${v.area.isNotEmpty ? ' · ${v.area}' : ''}${v.priceOf(item) > 0 ? ' · ${money(v.priceOf(item))}' : ''}', on: sellerId == v.id, onTap: () => set(() => sellerId = v.id)),
        ]),
        const SizedBox(height: 12),
        const Text('For', style: label),
        const SizedBox(height: 6),
        PetChips(pets: me.pets, selectedId: petId, onSelect: (id) => set(() => petId = id)),
        const SizedBox(height: 12),
        const Text('Quantity', style: label),
        Row(children: [
          IconButton(onPressed: qty > 1 ? () => set(() => qty--) : null, icon: const Icon(Icons.remove_circle_outline), tooltip: 'Less'),
          Text('$qty', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
          IconButton(onPressed: qty < 50 ? () => set(() => qty++) : null, icon: const Icon(Icons.add_circle_outline), tooltip: 'More'),
          const Spacer(),
          if (it.sellers.firstWhere((v) => v.id == sellerId).priceOf(item) > 0)
            Text('Total ${money(it.sellers.firstWhere((v) => v.id == sellerId).priceOf(item) * qty)}', style: FP.bold),
        ]),
        TextField(
          controller: msg,
          minLines: 2,
          maxLines: 4,
          decoration: InputDecoration(labelText: 'Details (optional)', hintText: item == 'Customized nameplates' ? 'Name to print, colour, shape…' : 'Size, colour, budget…'),
        ),
        const SizedBox(height: 14),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: () async {
            final ok = await runAction(ctx, () async {
              await AppScope.customer(ctx).requestService(kind: 'accessory', partnerId: sellerId, petId: petId, mode: '', message: msg.text, preferred: '', item: item, qty: qty);
              return true;
            });
            if (ok == true && ctx.mounted) {
              Navigator.pop(ctx);
              toast(context, "Buy request sent — we'll call you to confirm 🧸");
            }
          },
          child: const Text('Send buy request'),
        ),
      ]));
}
