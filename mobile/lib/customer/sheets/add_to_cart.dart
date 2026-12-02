import 'package:flutter/material.dart';

import '../../common/widgets.dart';
import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/logic.dart';
import '../../core/theme.dart';
import '../../models/catalog.dart';
import '../../routing/app_scope.dart';
import '../customer_controller.dart';
import '../customer_logic.dart';

/// "ADD" on a dish (startAdd()): one delivery = one day, so adding a different day's dish asks to replace the cart.
Future<void> startAdd(BuildContext context, Recipe r, String slot, String week, String day) async {
  final c = CustomerScope.read(context);
  if (c.cart.items.isNotEmpty && (c.cart.week != week || c.cart.day != day)) {
    final replace = await showFpSheet<bool>(context, (ctx, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Replace cart items?', style: FP.display(20)),
          const SizedBox(height: 8),
          Text.rich(TextSpan(style: const TextStyle(color: FP.inkSoft, fontSize: 15), children: [
            const TextSpan(text: 'Your cart has meals for '),
            TextSpan(text: kDayNames[c.cart.day], style: FP.bold),
            const TextSpan(text: '. Each delivery is cooked for one day — discard those and add meals for '),
            TextSpan(text: kDayNames[day], style: FP.bold),
            const TextSpan(text: ' instead?'),
          ])),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No'))),
            const SizedBox(width: 10),
            Expanded(child: FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Replace'))),
          ]),
        ]));
    if (replace != true || !context.mounted) return;
    c.clearCart();
  }
  if (context.mounted) await _portionSheet(context, r, slot, week, day);
}

/// Portion picker (portionSheet()). Treats & add-ons are added straight away as a "Pack".
Future<void> _portionSheet(BuildContext context, Recipe r, String slot, String week, String day) async {
  final c = CustomerScope.read(context);
  if (r.course != 'meal') {
    c.addLine(r, 'Pack', slot, week, day, 1);
    toast(context, 'Added ${r.name} 🐾');
    return;
  }
  final db = AppScope.read(context).db;
  final pet = c.pet(db.customers.firstOrNull);
  final rec = recommendedPortion(pet);
  var pick = rec;
  var qty = 1;
  await showFpSheet(context, (ctx, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          FoodArt(r, size: 64),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [VMark(r.diet), const SizedBox(width: 6), Expanded(child: Text(r.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)))]),
              Text(r.ingredients, style: FP.small),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        const Text.rich(TextSpan(children: [TextSpan(text: 'Choose portion ', style: FP.bold), TextSpan(text: '· required', style: TextStyle(color: FP.inkFaint, fontSize: 13))])),
        const SizedBox(height: 8),
        for (final p in kPortions)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: FpCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              border: BorderSide(color: pick == p.id ? FP.pine : FP.line, width: 1.5),
              color: pick == p.id ? FP.sage : Colors.white,
              onTap: () => set(() => pick = p.id),
              child: Row(children: [
                RadioDot(pick == p.id),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text(p.label, style: FP.bold),
                      if (p.id == rec && pet != null) FpBadge('Best for ${pet.name}', tone: Tone.mustard),
                    ]),
                    Text(p.hint, style: FP.tiny),
                  ]),
                ),
                Text(money(portionPrice(r.price, p.id)), style: FP.bold),
              ]),
            ),
          ),
        const Text('You can add comments, customizations and allergies at checkout.', style: FP.tiny),
        const SizedBox(height: 14),
        Row(children: [
          QtyStepper(qty: qty, onChange: (d) => set(() => qty = (qty + d).clamp(1, 20)), height: 48),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              onPressed: () {
                c.addLine(r, pick, slot, week, day, qty);
                Navigator.pop(ctx);
                toast(context, 'Added ${r.name} 🐾');
              },
              child: Text('Add item · ${money(portionPrice(r.price, pick) * qty)}'),
            ),
          ),
        ]),
      ]));
}

/// − qty + control (.add-btn).
class QtyStepper extends StatelessWidget {
  const QtyStepper({super.key, required this.qty, required this.onChange, this.height = 34, this.solid = false});
  final int qty;
  final ValueChanged<int> onChange;
  final double height;
  final bool solid;
  @override
  Widget build(BuildContext context) {
    final fg = solid ? Colors.white : FP.pine;
    return Container(
      height: height,
      decoration: BoxDecoration(color: solid ? FP.pine : Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: FP.pine, width: 1.4)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(visualDensity: VisualDensity.compact, onPressed: () => onChange(-1), icon: Icon(Icons.remove, size: 18, color: fg), tooltip: 'Remove one'),
        Text('$qty', style: TextStyle(fontWeight: FontWeight.w900, color: fg)),
        IconButton(visualDensity: VisualDensity.compact, onPressed: () => onChange(1), icon: Icon(Icons.add, size: 18, color: fg), tooltip: 'Add one'),
      ]),
    );
  }
}

/// ADD button or −/+ for a dish in a given slot/day (addControl()).
class AddControl extends StatelessWidget {
  const AddControl({super.key, required this.recipe, required this.slot, required this.week, required this.day, this.compact = false});
  final Recipe recipe;
  final String slot, week, day;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final c = CustomerScope.of(context);
    if (dayState(week, day) == 'past') {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: FP.creamSoft, borderRadius: BorderRadius.circular(10), border: Border.all(color: FP.line)),
        child: const Text('Served', style: TextStyle(color: FP.inkFaint, fontWeight: FontWeight.w800, fontSize: 13)),
      );
    }
    final q = c.qtyOf(recipe.id, slot, week, day);
    if (q > 0) return QtyStepper(qty: q, solid: true, height: compact ? 32 : 36, onChange: (d) => c.bump(recipe.id, slot, d));
    return SizedBox(
      height: compact ? 32 : 36,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: Size(compact ? 76 : 90, compact ? 32 : 36),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          foregroundColor: FP.pine,
          side: const BorderSide(color: FP.pine, width: 1.4),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(fontFamily: FP.body, fontWeight: FontWeight.w900, letterSpacing: .5),
        ),
        onPressed: () => startAdd(context, recipe, slot, week, day),
        child: const Text('ADD'),
      ),
    );
  }
}
