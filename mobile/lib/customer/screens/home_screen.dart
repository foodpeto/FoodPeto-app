import 'dart:math';

import 'package:flutter/material.dart';

import '../../common/widgets.dart';
import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/logic.dart';
import '../../core/theme.dart';
import '../../models/catalog.dart';
import '../../routing/app_scope.dart';
import '../customer_app.dart';
import '../customer_controller.dart';
import '../customer_logic.dart';
import '../sheets/add_to_cart.dart';
import '../sheets/address_sheet.dart';
import '../widgets.dart';
import 'pet_form.dart';

/// Home (#/home): address, search, pet switcher, free-meal reminder, banners, kitchen status,
/// today's dishes, categories, refer card, meal plans, trust points.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _banner(BuildContext context, PromoBanner b) {
    final c = CustomerScope.read(context);
    // Same banner actions as the web app.
    if (b.id == 'b2') {
      c.setCoupon('WELCOME50');
      toast(context, 'WELCOME50 will be applied at checkout');
      CustomerShell.tab.value = CustomerTab.menu;
    } else if (b.id == 'b3') {
      openSearch(context, 'puppy');
    } else if (b.id == 'b4') {
      CustomerShell.tab.value = CustomerTab.refer;
    } else {
      CustomerShell.tab.value = CustomerTab.menu;
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = AppScope.of(context).db;
    final c = CustomerScope.of(context);
    final me = db.customers.first;
    final p = c.pet(me);
    final a = c.addr(me);
    final r = db.referral;
    final wk = weekKey();
    final today = todayDay();
    final menu = db.publishedMenu(wk);
    final cats = homeCategories(db, p);
    final todays = menu == null ? <(Recipe, String)>[] : [
            for (final s in sectionsFor(menuSpeciesOf(p)))
              if (dishOf(db, wk, today, s.id, menuSpeciesOf(p)) case final d? when fitsPet(d, p)) (d, s.id),
          ];
    final plans = db.plans.where((x) => x.active);

    return ListView(padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 8), children: [
      // app bar: address + avatar
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Row(children: [
          Expanded(
            child: InkWell(
              onTap: () => showAddressSheet(context),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.location_on_outlined, size: 18, color: FP.mustard),
                  const SizedBox(width: 4),
                  Text(a?.label ?? 'Add address', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                  const Icon(Icons.keyboard_arrow_down, size: 18),
                ]),
                Text(a == null ? '' : '${a.line}, ${db.settings.city}', maxLines: 1, overflow: TextOverflow.ellipsis, style: FP.small),
              ]),
            ),
          ),
          InkWell(onTap: () => CustomerShell.tab.value = CustomerTab.profile, child: Avatar(initial(me.name))),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: FP.line, width: 1.5)),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => openSearch(context),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(children: [Icon(Icons.search, color: FP.inkFaint), SizedBox(width: 8), Text('Search “chicken bowl”, “khichdi”…', style: TextStyle(color: FP.inkFaint, fontWeight: FontWeight.w700))]),
            ),
          ),
        ),
      ),
      _section(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Cooking for', style: TextStyle(fontWeight: FontWeight.w700, color: FP.inkSoft, fontSize: 13)),
        const SizedBox(height: 8),
        PetChips(pets: me.pets, selectedId: p?.id, onSelect: c.selectPet, onAdd: () => showPetSheet(context, null)),
      ])),
      if (r.available > 0)
        _section(FpCard(
          onTap: () => openCart(context),
          gradient: const LinearGradient(colors: [Color(0xFFFFF1D0), FP.mustardSoft]),
          border: const BorderSide(color: FP.mustard, width: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(children: [
            const Text('🎁', style: TextStyle(fontSize: 34)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('You have ${r.available} free meal${r.available > 1 ? 's' : ''}!', style: const TextStyle(fontWeight: FontWeight.w800, color: FP.mustardDeep)),
                const Text('Switch it on at checkout — one bowl is on us.', style: TextStyle(fontSize: 13, color: FP.mustardDeep)),
              ]),
            ),
            const Icon(Icons.chevron_right, color: FP.mustardDeep),
          ]),
        )),
      if (db.banners.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 20),
          child: SizedBox(
            height: 160,
            child: PageView(
              controller: PageController(viewportFraction: .88),
              padEnds: false,
              children: [for (final b in db.banners) Padding(padding: const EdgeInsets.only(left: 16), child: _Banner(b, onTap: () => _banner(context, b)))],
            ),
          ),
        ),
      if (!db.settings.kitchenOpen)
        _section(const FpCard(
          color: FP.dangerSoft,
          padding: EdgeInsets.all(14),
          child: Text('🧑‍🍳 The kitchen is closed right now. You can still browse and schedule for upcoming days.', style: TextStyle(color: FP.danger, fontWeight: FontWeight.w800)),
        )),
      _section(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader(eyebrow: 'Today · ${kDayNames[today]}', title: 'Fresh from the kitchen', action: 'Full week →', onAction: () => CustomerShell.tab.value = CustomerTab.menu),
        if (menu == null)
          const FpCard(child: EmptyState(emoji: '🍳', text: "This week's menu is being finalised. Check back soon!"))
        else if (todays.isEmpty)
          FpCard(
            child: Wrap(children: [
              Text("No ${petKind(p)} bowls on today's menu. ", style: FP.small),
              GestureDetector(onTap: () => CustomerShell.tab.value = CustomerTab.menu, child: const Text('See the rest of the week →', style: TextStyle(color: FP.pine, fontWeight: FontWeight.w800, fontSize: 13))),
            ]),
          )
        else
          for (final (d, slot) in todays) Padding(padding: const EdgeInsets.only(bottom: 10), child: _TodayCard(d, slot, wk, today)),
        if (menu != null && menu.noteFor(menuSpeciesOf(p)).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(menu.noteFor(menuSpeciesOf(p)), style: const TextStyle(color: FP.mustardDeep, fontWeight: FontWeight.w700, fontSize: 13))),
      ])),
      _section(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader(title: "What's ${p?.name ?? 'your pet'} craving?"),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: .82,
          children: [
            for (final (id, e, l) in cats)
              InkWell(
                onTap: () => openSearch(context, id),
                child: Column(children: [
                  Container(width: 60, height: 60, alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: FP.line)), child: Text(e, style: const TextStyle(fontSize: 28))),
                  const SizedBox(height: 6),
                  Text(l, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                ]),
              ),
          ],
        ),
      ])),
      _section(FpCard(
        onTap: () => CustomerShell.tab.value = CustomerTab.refer,
        gradient: const LinearGradient(colors: [FP.pine, FP.pineDeep]),
        padding: const EdgeInsets.all(18),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Eyebrow('Refer & earn', color: FP.gold),
              const SizedBox(height: 4),
              Text('Invite ${r.per} friends, get 1 meal free', style: FP.display(21, color: FP.creamSoft)),
              const SizedBox(height: 8),
              PawProgress(n: r.towardNext, per: r.per),
              const SizedBox(height: 6),
              Text('${r.towardNext}/${r.per} friends have ordered · ${r.per - r.towardNext} to go', style: TextStyle(color: FP.creamSoft.withValues(alpha: .85), fontSize: 13)),
            ]),
          ),
          const Text('🎁', style: TextStyle(fontSize: 52)),
        ]),
      )),
      _section(Column(children: [
        SectionHeader(title: 'Meal plans', action: 'See all →', onAction: () => openPlans(context)),
        FpCard(
          onTap: () => openPlans(context),
          gradient: const LinearGradient(colors: [FP.mustardSoft, Colors.white]),
          child: Row(children: [
            const Text('📅', style: TextStyle(fontSize: 40)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Never run out of fresh food', style: FP.bold),
                Text('Weekly & monthly plans from ${money(plans.isEmpty ? 0 : plans.map((x) => x.price).reduce(min))}. Pause or skip anytime.', style: FP.small),
              ]),
            ),
            const Icon(Icons.chevron_right),
          ]),
        ),
      ])),
      _section(Column(children: [
        const SectionHeader(title: 'Why pet parents switch'),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.6,
          children: [
            for (final (e, t) in [('🍳', 'Cooked fresh daily'), ('✅', 'Zero preservatives'), ('🎯', '100% customised'), ('🩺', 'Vet-balanced recipes')])
              FpCard(padding: const EdgeInsets.all(12), child: Row(children: [Text(e, style: const TextStyle(fontSize: 22)), const SizedBox(width: 8), Expanded(child: Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)))])),
          ],
        ),
      ])),
      _section(FpCard(
        onTap: () => openHelpline(context),
        color: FP.olive,
        child: Row(children: [
          const ExcludeSemantics(child: Text('🐕', style: TextStyle(fontSize: 40))),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Lost a pet? Pet helpline', style: TextStyle(fontWeight: FontWeight.w800, color: FP.warmWhite)),
              Text('Alert our riders, call rescue groups, see pets missing near you.', style: TextStyle(fontSize: 13, color: FP.warmWhite.withValues(alpha: .85))),
            ]),
          ),
          const Icon(Icons.chevron_right, color: FP.warmWhite),
        ]),
      )),
      _section(FpCard(
        onTap: () => openAccessories(context),
        gradient: const LinearGradient(colors: [FP.sage, Colors.white]),
        child: const Row(children: [
          Text('🧸', style: TextStyle(fontSize: 40)),
          SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Buy pet accessories', style: FP.bold),
              Text('Toys, beds, grooming kits, custom nameplates & more from local sellers.', style: FP.small),
            ]),
          ),
          Icon(Icons.chevron_right),
        ]),
      )),
      SignOff('Fresh food for pets.\nHappy paws. 🐾', small: 'Made with love in ${db.settings.city} · ${db.settings.phone}'),
    ]);
  }

  Widget _section(Widget child) => Padding(padding: const EdgeInsets.fromLTRB(16, 20, 16, 0), child: child);
}

class _Banner extends StatelessWidget {
  const _Banner(this.b, {required this.onTap});
  final PromoBanner b;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final (gradient, fg) = switch (b.tone) {
      'mustard' => (const LinearGradient(colors: [Color(0xFFD69A3E), FP.mustardDeep]), FP.creamSoft),
      'sage' => (const LinearGradient(colors: [FP.sageDeep, Color(0xFFC6D9BC)]), FP.pineDeep),
      _ => (const LinearGradient(colors: [FP.pine, FP.pineDeep]), FP.creamSoft),
    };
    return Material(
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(gradient: gradient),
          padding: const EdgeInsets.all(18),
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(right: -8, bottom: -24, child: Transform.rotate(angle: -.14, child: Text(b.emoji, style: const TextStyle(fontSize: 86)))),
            Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FractionallySizedBox(widthFactor: .72, child: Text(b.title, style: FP.display(21, color: fg))),
                const SizedBox(height: 6),
                FractionallySizedBox(widthFactor: .64, child: Text(b.sub, style: TextStyle(color: fg.withValues(alpha: .9), fontWeight: FontWeight.w700, fontSize: 13))),
              ]),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: .95), borderRadius: BorderRadius.circular(99)),
                child: Text('${b.cta} →', style: const TextStyle(color: FP.pineDeep, fontWeight: FontWeight.w900, fontSize: 13)),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard(this.r, this.slot, this.week, this.day);
  final Recipe r;
  final String slot, week, day;
  @override
  Widget build(BuildContext context) => FpCard(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          FoodArt(r, size: 76),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(kSlotLabel[slot] ?? slot, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: FP.mustardDeep)),
              const SizedBox(height: 2),
              Row(children: [VMark(r.diet), const SizedBox(width: 6), Expanded(child: Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: FP.bold))]),
              Text(r.ingredients, maxLines: 1, overflow: TextOverflow.ellipsis, style: FP.small),
              const SizedBox(height: 6),
              Row(children: [Text('From ${money(r.price)}', style: FP.bold), const Spacer(), AddControl(recipe: r, slot: slot, week: week, day: day, compact: true)]),
            ]),
          ),
        ]),
      );
}
