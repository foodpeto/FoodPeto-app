import 'package:flutter/material.dart';

import '../../common/widgets.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../routing/app_scope.dart';
import '../rider_app.dart';
import '../rider_logic.dart';

/// Trip history (History()): latest 40 deliveries.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final db = AppScope.of(context).db;
    final done = myDone(db, riderMe(db)!.id);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 20, 16, 30), children: [
      Row(children: [Text('Trip history', style: FP.display(21)), const Spacer(), Text('${done.length} deliveries', style: FP.small)]),
      const SizedBox(height: 10),
      FpCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: done.isEmpty
            ? const EmptyState(emoji: '🛵', text: 'No trips yet.')
            : Column(children: [
                for (final o in done.take(40))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(children: [
                      const Text('✅', style: TextStyle(fontSize: 20)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('#${o.id} · ${o.address.area}', style: FP.bold),
                          Text('${fmtTrip(o.lastAt)} · ${o.address.km} km', style: FP.small),
                        ]),
                      ),
                      Text('+${money(o.pay)}', style: const TextStyle(color: FP.pine, fontWeight: FontWeight.w900)),
                    ]),
                  ),
              ]),
      ),
    ]);
  }
}
