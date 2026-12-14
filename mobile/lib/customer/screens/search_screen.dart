import 'package:flutter/material.dart';

import '../../common/widgets.dart';
import '../../core/constants.dart';
import '../../core/logic.dart';
import '../../core/theme.dart';
import '../../models/catalog.dart';
import '../../routing/app_scope.dart';
import '../customer_app.dart';
import '../customer_controller.dart';
import '../customer_logic.dart';
import '../widgets.dart';

/// Search & categories (#/search/:cat): dishes for the pet, with the next day/slot each is served this week.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.cat});
  final String? cat;
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late String? _cat = widget.cat;
  late final _q = TextEditingController(text: CustomerScope.read(context).query);

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final db = AppScope.of(context).db;
    final c = CustomerScope.of(context);
    final p = c.pet(db.customers.first);
    final q = c.query.trim().toLowerCase();
    final wk = weekKey();
    final day = todayDay();
    var list = catList(db, _cat, p);
    if (q.isNotEmpty) list = list.where((r) => '${r.name} ${r.ingredients}'.toLowerCase().contains(q)).toList();
    final menu = db.publishedMenu(wk);

    (String, String)? nextServing(Recipe r) {
      if (r.course != 'meal') return (day, 'anytime');
      if (menu == null) return null;
      for (var i = kDays.indexOf(day); i < 7; i++) {
        if (menu.has(kDays[i], r.id)) return (kDays[i], r.diet);
      }
      return null;
    }

    // dishes you can order first
    list = [...list.where((r) => nextServing(r) != null), ...list.where((r) => nextServing(r) == null)];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 16),
          child: TextField(
            controller: _q,
            autofocus: widget.cat == null,
            onChanged: (v) {
              c.query = v;
              c.changed();
            },
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search dishes or ingredients'),
          ),
        ),
      ),
      bottomNavigationBar: const SafeArea(child: FloatingBars()),
      body: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
        if (_cat != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: InputChip(
                label: Text(kCategoryTitles[_cat] ?? _cat!),
                selected: true,
                showCheckmark: false,
                selectedColor: FP.pine,
                labelStyle: const TextStyle(color: FP.creamSoft, fontWeight: FontWeight.w700),
                deleteIconColor: FP.creamSoft,
                onDeleted: () => setState(() => _cat = null),
              ),
            ),
          ),
        const SizedBox(height: 12),
        if (list.isEmpty)
          const EmptyState(emoji: '🔍', text: 'No dishes found.')
        else
          MenuCard(children: [
            for (final r in list)
              if (nextServing(r) case final ns?)
                DishRow(
                  recipe: r,
                  slot: ns.$2,
                  week: wk,
                  day: ns.$1,
                  badge: FpBadge(ns.$2 == 'anytime' ? 'Available today' : '${ns.$1 == day ? 'Today' : kDayNames[ns.$1]} · ${sectionLabel(ns.$2)}'),
                )
              else
                UnavailableDish(r),
          ]),
      ]),
    );
  }
}
