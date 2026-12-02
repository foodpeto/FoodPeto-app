import 'dart:math';

import 'package:flutter/material.dart';

import '../../common/widgets.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../routing/app_scope.dart';
import '../rider_logic.dart';

/// Earnings (Earnings()): last 7 days bar chart, trips, trip pay vs tips, next payout.
class EarningsScreen extends StatelessWidget {
  const EarningsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final db = AppScope.of(context).db;
    final me = riderMe(db)!;
    final done = myDone(db, me.id);
    final today = DateTime.now();
    final days = List.generate(7, (i) => DateTime(today.year, today.month, today.day - (6 - i)));
    final per = days.map((d) => done.where((o) => sameDay(o.lastAt, d)).fold<int>(0, (a, o) => a + o.pay)).toList();
    final peak = max(1, per.reduce(max));
    final now = today.millisecondsSinceEpoch;
    final recent = done.where((o) => now - o.lastAt < 7 * 864e5).toList();

    return ListView(padding: const EdgeInsets.fromLTRB(16, 20, 16, 30), children: [
      FpCard(
        child: Column(children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Eyebrow('This week'),
                Text(money(per.fold(0, (a, b) => a + b)), style: FP.display(40, color: FP.pine)),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text('${recent.length}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)), const Text('trips', style: FP.small)]),
          ]),
          const SizedBox(height: 10),
          SizedBox(
            height: 150,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Text(per[i] > 0 ? money(per[i]) : '', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: FP.inkSoft)),
                      const SizedBox(height: 4),
                      Container(
                        height: max(4, 100 * per[i] / peak),
                        decoration: BoxDecoration(color: i == 6 ? FP.pine : FP.pineSoft, borderRadius: const BorderRadius.vertical(top: Radius.circular(8), bottom: Radius.circular(4))),
                      ),
                      const SizedBox(height: 6),
                      Text(weekdayShort2(days[i]), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: FP.inkFaint)),
                    ]),
                  ),
                ),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      FpCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(children: [
          _row('Trip pay (₹30 base + ₹8/km)', money(recent.fold(0, (a, o) => a + o.riderPay)), true),
          _row('Customer tips', money(recent.fold(0, (a, o) => a + o.tip)), true),
          _row('Next payout', 'Monday · bank transfer', false),
        ]),
      ),
    ]);
  }

  Widget _row(String k, String v, bool line) => Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(border: line ? const Border(bottom: BorderSide(color: FP.line)) : null),
        child: Row(children: [Expanded(child: Text(k)), Text(v, style: FP.bold)]),
      );
}
