import 'package:flutter/material.dart';

import '../../common/auth/change_password.dart';
import '../../common/widgets.dart';
import '../../core/theme.dart';
import '../../routing/app_scope.dart';
import '../admin_logic.dart';

/// What each staff role can do (ROLE_INFO in web/admin/app.js).
const _roleInfo = {
  'owner': 'Everything, including staff accounts',
  'manager': 'Everything except staff accounts',
  'kitchen': 'Orders, partners on duty, weekly menu and recipes',
};

/// Staff account: who is signed in, change password, log out, update check.
class AdminAccountScreen extends StatelessWidget {
  const AdminAccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context);
    final db = repo.db;
    final s = db.session;
    final role = staffRole(db);
    final updates = AppScope.updatesOf(context);
    final name = s?.staffName ?? 'Staff';
    return ListView(padding: const EdgeInsets.fromLTRB(16, 20, 16, 30), children: [
      FpCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Avatar(initial(name), size: 56, fontSize: 24),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: FP.display(22)),
                Text(s?.email ?? '', style: FP.small),
              ]),
            ),
          ]),
          const Divider(),
          Row(children: [
            const Expanded(child: Text('Role', style: TextStyle(color: FP.inkSoft))),
            FpBadge(role[0].toUpperCase() + role.substring(1)),
          ]),
          const SizedBox(height: 6),
          Text(_roleInfo[role] ?? '', style: FP.small),
        ]),
      ),
      const SizedBox(height: 12),
      const FpCard(
        color: FP.sage,
        child: Text('Recipes, offers, customers, vets, staff and settings are managed in the web admin console.', style: TextStyle(fontSize: 13, color: FP.pine, fontWeight: FontWeight.w700)),
      ),
      const SizedBox(height: 16),
      OutlinedButton(onPressed: () => showChangePasswordSheet(context, note: false), child: const Text('🔒 Change password')),
      const SizedBox(height: 8),
      OutlinedButton.icon(onPressed: repo.logout, icon: const Icon(Icons.logout), label: const Text('Log out')),
      const SizedBox(height: 18),
      Center(
        child: InkWell(
          onTap: () async {
            final offered = await updates.check();
            if (!offered && context.mounted) toast(context, "You're up to date ✓");
          },
          child: Text('FoodPeto ${updates.installedName != null ? 'app v${updates.installedName}' : 'app'} · Check for updates', style: const TextStyle(fontSize: 11.5, color: FP.inkFaint)),
        ),
      ),
    ]);
  }
}
