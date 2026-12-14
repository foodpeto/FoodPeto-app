import 'package:flutter/material.dart';

import '../common/widgets.dart';
import '../core/constants.dart';
import '../core/format.dart';
import '../core/logic.dart';
import '../core/theme.dart';
import '../models/catalog.dart';
import '../models/customer.dart';
import '../routing/app_scope.dart';
import 'customer_controller.dart';
import 'customer_logic.dart';
import 'sheets/add_to_cart.dart';

/// One dish in the menu / search list (dishRow()).
class DishRow extends StatelessWidget {
  const DishRow({super.key, required this.recipe, required this.slot, required this.week, required this.day, this.badge});
  final Recipe recipe;
  final String slot, week, day;
  final Widget? badge;
  @override
  Widget build(BuildContext context) {
    final db = AppScope.of(context).db;
    final p = CustomerScope.of(context).pet(db.customers.firstOrNull);
    final r = recipe;
    final hit = allergyHit(r, p);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (badge != null) Padding(padding: const EdgeInsets.only(bottom: 4), child: badge!),
            Row(children: [
              VMark(r.diet),
              if (r.tags.isNotEmpty) ...[const SizedBox(width: 6), FpBadge('★ ${r.tags.first}', tone: Tone.mustard)],
            ]),
            const SizedBox(height: 4),
            Text(r.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            Text.rich(TextSpan(children: [
              for (final (i, (price, unit)) in (r.course == 'meal' ? [for (final x in kPortions) (portionPrice(r, x.id), x.id)] : [(r.price, '· per pack')]).indexed) ...[
                TextSpan(text: '${i > 0 ? '  ·  ' : ''}${money(price)}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                TextSpan(text: ' $unit', style: const TextStyle(color: FP.inkFaint, fontSize: 13, fontWeight: FontWeight.w700)),
              ],
            ])),
            const SizedBox(height: 4),
            Row(children: [
              const Icon(Icons.star_rounded, size: 15, color: FP.veg),
              Text(r.ratings == 0 ? ' New' : ' ${r.rating}', style: const TextStyle(color: FP.veg, fontWeight: FontWeight.w800, fontSize: 13)),
              Text('  ${[if (r.ratings > 0) '(${r.ratings})', if (r.kcal > 0) '${r.kcal} kcal'].join(' · ')}', style: const TextStyle(color: FP.inkFaint, fontSize: 13)),
            ]),
            const SizedBox(height: 4),
            Text(r.ingredients, style: FP.small),
            if (hit != null && p != null) ...[
              const SizedBox(height: 6),
              Text('⚠ Contains ${hit.toLowerCase()} — ${p.name} is allergic', style: const TextStyle(color: FP.danger, fontWeight: FontWeight.w800, fontSize: 12.5)),
            ],
          ]),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 118,
          child: Column(children: [
            FoodArt(r, size: 118),
            Transform.translate(offset: const Offset(0, -16), child: AddControl(recipe: r, slot: slot, week: week, day: day)),
            if (r.course == 'meal') Transform.translate(offset: const Offset(0, -12), child: const Text('Customisable', style: TextStyle(fontSize: 11, color: FP.inkFaint, fontWeight: FontWeight.w700))),
          ]),
        ),
      ]),
    );
  }
}

/// Dimmed dish that isn't served this week (search results).
class UnavailableDish extends StatelessWidget {
  const UnavailableDish(this.r, {super.key});
  final Recipe r;
  @override
  Widget build(BuildContext context) => Opacity(
        opacity: .75,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                VMark(r.diet),
                const SizedBox(height: 4),
                Text(r.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                Text(r.ingredients, style: FP.small),
                const SizedBox(height: 6),
                const FpBadge("Not on this week's menu", tone: Tone.line),
              ]),
            ),
            FoodArt(r, size: 90),
          ]),
        ),
      );
}

/// Menu card containing dish rows separated by dashed lines (.menu-card).
class MenuCard extends StatelessWidget {
  const MenuCard({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => FpCard(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) const DashedLine(margin: EdgeInsets.zero), children[i]],
        ]),
      );
}

/// Row of pet chips with the selected pet highlighted (pets-row).
class PetChips extends StatelessWidget {
  const PetChips({super.key, required this.pets, required this.selectedId, required this.onSelect, this.onAdd});
  final List<Pet> pets;
  final String? selectedId;
  final ValueChanged<String> onSelect;
  final VoidCallback? onAdd;
  @override
  Widget build(BuildContext context) {
    Widget chip(String emoji, String label, bool on, VoidCallback onTap) => Material(
          color: on ? FP.sage : Colors.white,
          shape: StadiumBorder(side: BorderSide(color: on ? FP.pine : FP.line, width: 1.5)),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 5, 14, 5),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 30, height: 30, alignment: Alignment.center, decoration: const BoxDecoration(color: FP.cream, shape: BoxShape.circle), child: Text(emoji, style: const TextStyle(fontSize: 16))),
                const SizedBox(width: 8),
                Text(label, style: TextStyle(fontWeight: FontWeight.w800, color: on ? FP.pine : FP.ink)),
              ]),
            ),
          ),
        );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final p in pets) Padding(padding: const EdgeInsets.only(right: 8), child: chip(p.emoji, p.name, p.id == selectedId, () => onSelect(p.id))),
        if (onAdd != null) chip('＋', 'Add pet', false, onAdd!),
      ]),
    );
  }
}

/// Referral progress paws (pawProgress()).
class PawProgress extends StatelessWidget {
  const PawProgress({super.key, required this.n, required this.per, this.big = false});
  final int n, per;
  final bool big;
  @override
  Widget build(BuildContext context) {
    final size = big ? 46.0 : 30.0;
    return Wrap(
      spacing: 6,
      alignment: big ? WrapAlignment.center : WrapAlignment.start,
      children: List.generate(per, (i) {
        final on = i < n;
        return Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: big ? (on ? FP.mustardSoft : FP.cream) : (on ? FP.gold : Colors.white.withValues(alpha: .14)),
            border: big ? Border.all(color: on ? FP.mustard : FP.line, width: 1.5) : null,
          ),
          child: Opacity(opacity: on ? 1 : .45, child: Text('🐾', style: TextStyle(fontSize: big ? 22 : 15))),
        );
      }),
    );
  }
}

/// Green header used by Menu, Refer, Plans, Vets, Profile (.week-head).
class GreenHeader extends StatelessWidget {
  const GreenHeader({super.key, this.back, this.onBack, this.trailing, this.eyebrow, this.title, this.subtitle, this.bottom, this.child});
  final String? back, eyebrow, title, subtitle;
  final VoidCallback? onBack;
  final Widget? trailing, bottom, child;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 12, 16, 20),
        decoration: const BoxDecoration(color: FP.pine, borderRadius: BorderRadius.vertical(bottom: Radius.circular(24))),
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: FP.creamSoft),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (back != null || trailing != null)
              Row(children: [
                if (back != null)
                  InkWell(
                    onTap: onBack ?? () => Navigator.of(context).maybePop(),
                    child: Row(children: [const Icon(Icons.chevron_left, color: FP.sageDeep), Text(back!, style: const TextStyle(color: FP.sageDeep, fontWeight: FontWeight.w700))]),
                  ),
                const Spacer(),
                ?trailing,
              ]),
            ?child,
            if (eyebrow != null) ...[const SizedBox(height: 12), Eyebrow(eyebrow!, color: FP.gold)],
            if (title != null) ...[const SizedBox(height: 4), Text(title!, style: FP.display(28, color: FP.creamSoft))],
            if (subtitle != null) ...[const SizedBox(height: 6), Text(subtitle!, style: TextStyle(fontSize: 13, color: FP.creamSoft.withValues(alpha: .85)))],
            if (bottom != null) ...[const SizedBox(height: 14), bottom!],
          ]),
        ),
      );
}
