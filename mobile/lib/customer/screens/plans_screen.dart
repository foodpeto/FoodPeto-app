import 'dart:math';

import 'package:flutter/material.dart';

import '../../common/widgets.dart';
import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/catalog.dart';
import '../../routing/app_scope.dart';
import '../customer_app.dart';
import '../customer_controller.dart';
import '../customer_logic.dart';
import '../widgets.dart';

/// Meal plans (#/plans): your subscriptions (pause / resume) and plans to subscribe to.
class PlansScreen extends StatelessWidget {
  const PlansScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final db = AppScope.of(context).db;
    final me = db.customers.first;
    final plans = db.plans.where((x) => x.active).toList();
    final now = DateTime.now().millisecondsSinceEpoch;
    return Scaffold(
      bottomNavigationBar: const SafeArea(child: FloatingBars()),
      body: ListView(padding: EdgeInsets.zero, children: [
        const GreenHeader(back: 'Home', eyebrow: 'Flexible meal plans', title: 'Fresh bowls on autopilot', subtitle: 'Weekly or monthly. Pause, skip, or change meals anytime.'),
        if (db.subscriptions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SectionHeader(title: 'Your subscriptions'),
              for (final s in db.subscriptions)
                Builder(builder: (context) {
                  final pl = db.plan(s.planId);
                  final days = pl?.days ?? 1;
                  final p = me.pets.where((x) => x.id == s.petId).firstOrNull;
                  final left = max(0, ((s.start + days * 864e5 - now) / 864e5).ceil());
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: FpCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(child: Text('${pl?.name ?? 'Plan'} · ${p?.emoji ?? '🐶'} ${p?.name ?? ''}', style: FP.bold)),
                          FpBadge(s.status, tone: s.status == 'active' ? Tone.sage : Tone.mustard),
                        ]),
                        Text('${sectionLabel(s.diet)}${s.portion == null ? '' : ' · ${s.portion}'} · ${s.slot} · $left days left', style: FP.small),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(9),
                          child: LinearProgressIndicator(value: (1 - left / days).clamp(0, 1), minHeight: 6, color: FP.pine, backgroundColor: FP.sage),
                        ),
                        const SizedBox(height: 10),
                        s.status == 'active'
                            ? OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36)), onPressed: () => _setSub(context, s.id, 'paused'), child: const Text('Pause'))
                            : FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(0, 36)), onPressed: () => _setSub(context, s.id, 'active'), child: const Text('Resume')),
                      ]),
                    ),
                  );
                }),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
          child: Column(children: [
            for (var i = 0; i < plans.length; i++) Padding(padding: const EdgeInsets.only(bottom: 14), child: _PlanCard(plans[i], featured: i == 1)),
          ]),
        ),
        const SignOff('Pause, skip or cancel anytime. 🐾'),
      ]),
    );
  }

  static Future<void> _setSub(BuildContext context, String id, String status) async {
    final ok = await runAction(context, () async {
      await AppScope.customer(context).setSubStatus(id, status);
      return true;
    });
    if (ok == true && context.mounted) toast(context, status == 'paused' ? 'Plan paused — no deliveries until you resume' : 'Plan resumed 🐾');
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard(this.pl, {required this.featured});
  final Plan pl;
  final bool featured;
  @override
  Widget build(BuildContext context) {
    final meals = pl.days * pl.mealsPerDay;
    return Stack(children: [
      FpCard(
        padding: const EdgeInsets.all(18),
        border: featured ? const BorderSide(color: FP.pine, width: 2) : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Eyebrow('$meals bowls · ${pl.days} days'),
          const SizedBox(height: 4),
          Text(pl.name, style: FP.display(22)),
          const SizedBox(height: 4),
          if (pl.prices != null) ...[
            Text(pl.desc, style: FP.small),
            const SizedBox(height: 8),
            _PriceTable(pl),
          ] else ...[
            Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: 8, children: [
              Text(money(pl.price), style: FP.display(30)),
              if (pl.mrp > pl.price) ...[
                Text(money(pl.mrp), style: const TextStyle(decoration: TextDecoration.lineThrough, color: FP.inkFaint)),
                FpBadge('Save ${((1 - pl.price / pl.mrp) * 100).round()}%'),
              ],
            ]),
            const SizedBox(height: 4),
            Text('${money((pl.price / (meals == 0 ? 1 : meals)).round())} per meal · ${pl.desc}', style: FP.small),
          ],
          const SizedBox(height: 10),
          for (final perk in ['Follows the weekly menu', 'Allergen-safe swaps included', 'Free delivery on every drop'])
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text.rich(TextSpan(children: [const TextSpan(text: '✓  ', style: TextStyle(color: FP.pine, fontWeight: FontWeight.w900)), TextSpan(text: perk)]), style: const TextStyle(fontSize: 13.5, color: FP.inkSoft, fontWeight: FontWeight.w700)),
            ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: featured
                ? FilledButton(onPressed: () => _subscribeSheet(context, pl), child: Text('Choose ${pl.name}'))
                : OutlinedButton(onPressed: () => _subscribeSheet(context, pl), child: Text('Choose ${pl.name}')),
          ),
        ]),
      ),
      if (pl.badge.isNotEmpty)
        Positioned(
          top: 14,
          right: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: const BoxDecoration(color: FP.mustard, borderRadius: BorderRadius.horizontal(left: Radius.circular(8))),
            child: Text(pl.badge.toUpperCase(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: .5)),
          ),
        ),
    ]);
  }
}

/// Plan prices by section and bowl size (planPrices()).
class _PriceTable extends StatelessWidget {
  const _PriceTable(this.pl);
  final Plan pl;
  @override
  Widget build(BuildContext context) {
    Widget cell(String t, {TextStyle style = FP.bold, TextAlign align = TextAlign.right}) =>
        Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(t, textAlign: align, style: style));
    return Table(
      columnWidths: const {0: FlexColumnWidth(1.4)},
      border: const TableBorder(horizontalInside: BorderSide(color: FP.line)),
      children: [
        TableRow(children: [cell(''), for (final x in kPortions) cell(x.id, style: FP.small)]),
        for (final s in kSections)
          TableRow(children: [
            cell('${s.emoji} ${s.label}', align: TextAlign.left),
            for (final x in kPortions) cell(money(pl.priceFor(s.id, x.id))),
          ]),
      ],
    );
  }
}

/// Subscribe sheet (A.plan()).
Future<void> _subscribeSheet(BuildContext context, Plan pl) {
  final db = AppScope.read(context).db;
  final c = CustomerScope.read(context);
  final me = db.customers.first;
  var p = c.pet(me)!;
  var diet = p.diet == 'veg' ? 'veg' : 'nonveg';
  var portion = recommendedPortion(p);
  var slot = kDeliverySlots[2];
  final a = c.addr(me);
  return showFpSheet(context, (ctx, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Eyebrow('${pl.days * pl.mealsPerDay} bowls · ${pl.days} days'),
        const SizedBox(height: 4),
        Text('${pl.name} — ${money(pl.priceFor(diet, portion))}', style: FP.display(22)),
        const SizedBox(height: 14),
        const Text('For', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: FP.inkSoft)),
        const SizedBox(height: 6),
        PetChips(pets: me.pets, selectedId: p.id, onSelect: (id) => set(() {
              p = me.pets.firstWhere((x) => x.id == id);
              if (p.diet == 'veg') diet = 'veg';
              portion = recommendedPortion(p);
            })),
        const SizedBox(height: 12),
        const Text('Bowls', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: FP.inkSoft)),
        const SizedBox(height: 6),
        FpSeg(options: [for (final s in kSections) if (p.diet != 'veg' || s.id == 'veg') (s.id, '${s.emoji} ${s.label}')], value: diet, onChanged: (v) => set(() => diet = v)),
        if (pl.prices != null) ...[
          const SizedBox(height: 12),
          const Text('Bowl size', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: FP.inkSoft)),
          const SizedBox(height: 6),
          FpSeg(options: [for (final x in kPortions) (x.id, x.id)], value: portion, onChanged: (v) => set(() => portion = v)),
        ],
        const SizedBox(height: 12),
        const Text('Delivery time', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: FP.inkSoft)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final s in kDeliverySlots) FpChip(s, on: slot == s, onTap: () => set(() => slot = s))]),
        const SizedBox(height: 14),
        FpCard(
          color: FP.sage,
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Starts tomorrow', style: FP.bold),
            Text('Delivered to ${a?.label ?? ''} · ${a?.line ?? ''}', style: FP.small),
          ]),
        ),
        const SizedBox(height: 14),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: () async {
            final ok = await runAction(ctx, () async {
              await AppScope.customer(ctx).subscribePlan(planId: pl.id, petId: p.id, diet: diet, portion: portion, slot: slot);
              return true;
            });
            if (ok == true && ctx.mounted) {
              Navigator.pop(ctx);
              toast(context, '🎉 ${pl.name} activated for ${p.name}');
            }
          },
          child: Text('Subscribe · ${money(pl.priceFor(diet, portion))}'),
        ),
        const SizedBox(height: 8),
        const Text('Test mode — no payment is taken.', textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: FP.inkFaint)),
      ]));
}
