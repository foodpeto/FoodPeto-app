import 'package:flutter/material.dart';

import '../../common/widgets.dart';
import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/logic.dart';
import '../../core/theme.dart';
import '../../routing/app_scope.dart';
import '../customer_app.dart';
import '../customer_controller.dart';
import '../customer_logic.dart';
import '../widgets.dart';

/// Weekly menu (#/menu): this/next week, day tabs, pet filter, veg-only, Non-veg / Egg meal / Veg sections, treats & add-ons.
class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final db = AppScope.of(context).db;
    final c = CustomerScope.of(context);
    final me = db.customers.first;
    final p = c.pet(me);
    final wk = addWeeks(weekKey(), c.weekOffset);
    final menu = db.publishedMenu(wk);
    // On this week, a past day jumps back to today unless the user picked it.
    if (c.weekOffset == 0 && dayState(wk, c.day) == 'past' && !c.dayTouched) c.day = todayDay();
    final vegOnly = c.vegOnly || p?.diet == 'veg';
    final extras = db.recipes.where((r) => r.course != 'meal' && r.available && fitsPet(r, p) && (!vegOnly || r.diet == 'veg')).toList();
    final st = dayState(wk, c.day);

    Widget sectionBlock(MenuSection s) {
      final r = dishOf(db, wk, c.day, s.id);
      Widget note(String t) => Padding(padding: const EdgeInsets.all(18), child: Text(t, textAlign: TextAlign.center, style: FP.small));
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _SlotHead(emoji: s.emoji, title: s.label, sub: s.sub),
        MenuCard(children: [
          if (r == null)
            note('No ${s.label.toLowerCase()} bowl on ${kDayNames[c.day]} — try another day.')
          else if (p != null && !fitsPet(r, p))
            note('${r.name}\nNot for ${p.name} — ${whyNot(r, p)}.')
          else
            DishRow(recipe: r, slot: s.id, week: wk, day: c.day),
        ]),
      ]);
    }

    return ListView(padding: EdgeInsets.zero, children: [
      GreenHeader(
        back: 'Home',
        onBack: () => CustomerShell.tab.value = CustomerTab.home,
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14), borderRadius: BorderRadius.circular(99)),
          child: Text(menu != null ? '● Published' : 'Coming soon', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 11.5)),
        ),
        eyebrow: 'Weekly menu · ${weekLabel(wk)}',
        title: 'A new menu every week',
        subtitle: db.settings.cutoff,
        bottom: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: .12), borderRadius: BorderRadius.circular(99)),
          child: Row(children: [
            for (final (o, l) in [(0, 'This week'), (1, 'Next week')])
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    c.weekOffset = o;
                    c.day = o == 1 ? 'mon' : todayDay();
                    c.dayTouched = false;
                    c.changed();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: c.weekOffset == o ? FP.creamSoft : Colors.transparent, borderRadius: BorderRadius.circular(99)),
                    child: Text(l, style: TextStyle(fontWeight: FontWeight.w800, color: c.weekOffset == o ? FP.pine : FP.creamSoft)),
                  ),
                ),
              ),
          ]),
        ),
      ),
      if (menu == null)
        EmptyState(
          emoji: '👩‍🍳',
          title: "Next week's menu drops soon",
          text: "Our chefs are planning fresh recipes. It'll appear here the moment it's published.",
          action: OutlinedButton(
            onPressed: () {
              c.weekOffset = 0;
              c.day = todayDay();
              c.dayTouched = false;
              c.changed();
            },
            child: const Text('Back to this week'),
          ),
        )
      else ...[
        // day tabs
        SizedBox(
          height: 78,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(12, 12, 12, 0), children: [
            for (final d in kDays) _DayTab(day: d, date: dateOf(wk, d), state: dayState(wk, d), on: c.day == d, onTap: () {
              c.day = d;
              c.dayTouched = true;
              c.changed();
            }),
          ]),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Row(children: [
            for (final x in me.pets) Padding(padding: const EdgeInsets.only(right: 8), child: FpChip('${x.emoji} ${x.name}', on: p?.id == x.id, onTap: () => c.selectPet(x.id))),
            if (p != null && p.diet == 'veg')
              const FpChip('🥦 Veg only')
            else
              InkWell(
                onTap: () {
                  c.vegOnly = !c.vegOnly;
                  c.changed();
                },
                child: Row(children: [
                  Switch(value: c.vegOnly, onChanged: (v) {
                    c.vegOnly = v;
                    c.changed();
                  }),
                  const Text('Veg only', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                ]),
              ),
            const SizedBox(width: 8),
            FpChip('${recommendedPortion(p)} bowl'),
          ]),
        ),
        if (menu.note.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 0), child: Text(menu.note, style: const TextStyle(color: FP.mustardDeep, fontWeight: FontWeight.w700, fontSize: 13))),
        if (st == 'past')
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: FpCard(padding: const EdgeInsets.all(12), child: Text("⏱ ${kDayNames[c.day]}'s bowls have been served. Pick today or an upcoming day to order.", style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5))),
          )
        else if (st == 'future')
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: FpCard(color: FP.sage, padding: const EdgeInsets.all(12), child: Text('📅 Pre-order for ${fmtDay(dateOf(wk, c.day))} — cooked fresh that morning.', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5))),
          ),
        for (final s in kSections)
          if (!vegOnly || s.id == 'veg') sectionBlock(s),
        if (extras.isNotEmpty) ...[
          _SlotHead(emoji: petKind(p) == 'cat' ? '🐟' : '🦴', title: 'Treats & add-ons', sub: 'Available every day'),
          MenuCard(children: [for (final r in extras) DishRow(recipe: r, slot: 'anytime', week: wk, day: c.day)]),
        ],
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 20, 16, 0),
          child: FpCard(
            color: FP.mustardSoft,
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('🥗 Nutrition split', style: FP.bold),
              SizedBox(height: 4),
              Text('Non-veg bowls: 50% protein · 25% carbs · 20% veg · 5% fat. Veg bowls: 30% protein · 30% carbs · 30% veg · 10% fat. Vegetarian diets can run short on taurine, L-carnitine & B12 — ask your vet about a supplement.', style: FP.small),
            ]),
          ),
        ),
      ],
      const SignOff('Every recipe is human-grade. 🐾'),
    ]);
  }
}

class _SlotHead extends StatelessWidget {
  const _SlotHead({required this.emoji, required this.title, required this.sub});
  final String emoji, title, sub;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 10),
        child: Row(children: [
          Text(emoji, style: const TextStyle(fontSize: 24)),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: FP.display(19)), Text(sub, style: FP.small)]),
        ]),
      );
}

class _DayTab extends StatelessWidget {
  const _DayTab({required this.day, required this.date, required this.state, required this.on, required this.onTap});
  final String day, state;
  final DateTime date;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final past = state == 'past';
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: on ? FP.pine : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: on ? FP.pine : FP.line)),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Opacity(
            opacity: past && !on ? .5 : 1,
            child: SizedBox(
              width: 50,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(day.toUpperCase(), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: on ? FP.creamSoft : FP.inkSoft)),
                Text('${date.day}', style: FP.display(19, color: on ? FP.creamSoft : FP.ink)),
                if (state == 'today') Container(width: 5, height: 5, margin: const EdgeInsets.only(top: 2), decoration: BoxDecoration(shape: BoxShape.circle, color: on ? FP.gold : FP.mustard)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
