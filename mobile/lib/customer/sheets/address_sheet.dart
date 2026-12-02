import 'package:flutter/material.dart';

import '../../common/widgets.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../routing/app_scope.dart';
import '../customer_controller.dart';

/// Choose or add a delivery address (addrSheet()).
Future<void> showAddressSheet(BuildContext context) {
  final label = TextEditingController(), line = TextEditingController();
  var area = kAreas.first.name;
  return showFpSheet(context, (ctx, set) {
    final repo = AppScope.of(ctx);
    final c = CustomerScope.read(context);
    final me = repo.db.customers.first;
    final selected = c.addr(me);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Choose a delivery address', style: FP.display(20)),
      const SizedBox(height: 10),
      for (final a in me.addresses)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Text(a.label == 'Home' ? '🏠' : a.label == 'Work' ? '🏢' : '📍', style: const TextStyle(fontSize: 22)),
          title: Text(a.label, style: FP.bold),
          subtitle: Text('${a.line} · ${a.km} km from kitchen', style: FP.small),
          trailing: selected?.id == a.id ? const FpBadge('Selected') : null,
          onTap: () {
            c.selectAddr(a.id);
            Navigator.pop(ctx);
          },
        ),
      const Divider(),
      const Text('Add new address', style: FP.bold),
      const SizedBox(height: 8),
      Row(children: [
        SizedBox(width: 130, child: TextField(controller: label, decoration: const InputDecoration(hintText: "Label (e.g. Mom's)"))),
        const SizedBox(width: 8),
        Expanded(
          child: DropdownButtonFormField<String>(
            initialValue: area,
            isExpanded: true,
            items: [for (final a in kAreas) DropdownMenuItem(value: a.name, child: Text(a.name))],
            onChanged: (v) => area = v ?? area,
          ),
        ),
      ]),
      const SizedBox(height: 8),
      TextField(controller: line, decoration: const InputDecoration(hintText: 'House / flat, street')),
      const SizedBox(height: 8),
      FilledButton(
        onPressed: () async {
          final l = line.text.trim();
          if (l.isEmpty) return toast(ctx, 'Enter the street address');
          final list = [
            ...me.addresses.map((a) => a.toJson()),
            {'label': label.text.trim().isEmpty ? 'Other' : label.text.trim(), 'area': area, 'line': l},
          ];
          final ok = await runAction(ctx, () async {
            await AppScope.customer(ctx).updateAddresses(list);
            return true;
          });
          if (ok != true || !ctx.mounted) return;
          final now = AppScope.read(ctx).db.customers.first.addresses;
          c.selectAddr(now.last.id);
          Navigator.pop(ctx);
        },
        child: const Text('Save address'),
      ),
    ]);
  });
}
