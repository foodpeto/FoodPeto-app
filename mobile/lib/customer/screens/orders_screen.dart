import 'package:flutter/material.dart';

import '../../common/widgets.dart';
import '../../core/format.dart';
import '../../core/constants.dart';
import '../../core/logic.dart';
import '../../core/theme.dart';
import '../../models/order.dart';
import '../../routing/app_scope.dart';
import '../customer_app.dart';
import '../customer_controller.dart';
import '../customer_logic.dart';

/// Your orders (#/orders): active and past orders, track, rating, reorder.
class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key});

  /// Reorder (A.reorder()): rebuild the cart for today with dishes that are still available, suitable and on today's menu.
  static void reorder(BuildContext context, Order o) {
    final db = AppScope.read(context).db;
    final c = CustomerScope.read(context);
    final p = c.pet(db.customers.first);
    final wk = weekKey();
    final day = todayDay();
    var skipped = 0;
    c.clearCart();
    for (final i in o.items) {
      final r = db.recipe(i.recipeId);
      if (r != null && r.available && fitsPet(r, p) && (r.course != 'meal' || onMenu(db, wk, day, r.id))) {
        final meal = r.course == 'meal';
        c.addLine(r, !meal ? 'Pack' : kPortions.any((x) => x.id == i.portion) ? i.portion : recommendedPortion(p), meal ? r.diet : 'anytime', wk, day, i.qty);
      } else {
        skipped += 1;
      }
    }
    if (c.cart.items.isEmpty) {
      toast(context, "Those dishes aren't on today's menu — pick from this week's menu");
      goTab(context, CustomerTab.menu);
      return;
    }
    if (skipped > 0) toast(context, "$skipped item${skipped > 1 ? "s aren't" : " isn't"} on today's menu and ${skipped > 1 ? 'were' : 'was'} skipped");
    openCart(context);
  }

  @override
  Widget build(BuildContext context) {
    final db = AppScope.of(context).db;
    final list = [...db.orders]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final top = MediaQuery.paddingOf(context).top;
    if (list.isEmpty) {
      return ListView(padding: EdgeInsets.only(top: top + 12), children: [
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text('Your orders', style: FP.display(24))),
        EmptyState(emoji: '🧾', text: 'No orders yet.', action: FilledButton(onPressed: () => CustomerShell.tab.value = CustomerTab.menu, child: const Text('Order fresh food'))),
      ]);
    }
    final act = list.where((o) => o.isActive).toList();
    final past = list.where((o) => !o.isActive).toList();
    return ListView(padding: EdgeInsets.fromLTRB(16, top + 12, 16, 120), children: [
      Text('Your orders', style: FP.display(24)),
      if (act.isNotEmpty) ...[const SizedBox(height: 10), const Eyebrow('Active'), const SizedBox(height: 10), for (final o in act) _OrderCard(o)],
      const SizedBox(height: 14),
      const Eyebrow('Past orders'),
      const SizedBox(height: 10),
      if (past.isEmpty) const Text('None yet.', style: FP.small) else for (final o in past) _OrderCard(o),
    ]);
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard(this.o);
  final Order o;
  @override
  Widget build(BuildContext context) {
    final names = o.items.map((i) => i.name).join(', ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: FpCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(children: [
          InkWell(
            onTap: () => openTrack(context, o.id),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(names.length > 52 ? '${names.substring(0, 52)}…' : names, style: FP.bold),
                  Text('#${o.id} · ${fmtDay(o.createdAt)} · ${money(o.total)}', style: FP.small),
                ]),
              ),
              StatusBadge(o.status),
            ]),
          ),
          const DashedLine(),
          Row(children: [
            if (o.rating != null)
              Text(stars(o.rating!), style: const TextStyle(color: FP.mustard))
            else if (o.isActive)
              InkWell(onTap: () => openTrack(context, o.id), child: const Text('Track order →', style: TextStyle(color: FP.pine, fontWeight: FontWeight.w800, fontSize: 13)))
            else
              const Text('Not rated', style: FP.small),
            const Spacer(),
            if (!o.isActive) OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36)), onPressed: () => OrdersScreen.reorder(context, o), child: const Text('↻ Reorder')),
          ]),
        ]),
      ),
    );
  }
}
