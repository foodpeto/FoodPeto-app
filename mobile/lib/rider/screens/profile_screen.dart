import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../common/auth/change_password.dart';
import '../../common/auth/delete_account.dart';
import '../../common/widgets.dart';
import '../../core/theme.dart';
import '../../routing/app_scope.dart';
import '../rider_logic.dart';

/// Partner profile (Profile()): details, verification badges, support, change password, log out, update check.
class RiderProfileScreen extends StatelessWidget {
  const RiderProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context);
    final db = repo.db;
    final r = riderMe(db)!;
    final phone = db.settings.phone;
    final updates = AppScope.updatesOf(context);
    Widget kv(String k, Widget v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [Expanded(child: Text(k, style: const TextStyle(color: FP.inkSoft))), v]),
        );
    return ListView(padding: const EdgeInsets.fromLTRB(16, 20, 16, 30), children: [
      FpCard(
        child: Column(children: [
          Row(children: [
            Avatar(initial(r.name), size: 56, fontSize: 24),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.name, style: FP.display(22)),
                Text(r.email, style: FP.small),
                Text('+91 ${r.phone} · Partner since ${r.joined}', style: FP.small),
              ]),
            ),
          ]),
          const Divider(),
          kv('Vehicle', Flexible(child: Text(r.vehicle, textAlign: TextAlign.right, style: FP.bold))),
          kv('Area', Text((r.area ?? '').isNotEmpty ? r.area! : 'All of ${db.settings.city}', style: FP.bold)),
          kv('Driving licence', const FpBadge('Verified')),
          kv('Aadhaar KYC', const FpBadge('Verified')),
          kv('Food-safety training', const FpBadge('Completed')),
        ]),
      ),
      const SizedBox(height: 16),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(foregroundColor: FP.whatsapp),
        onPressed: () => launchUrl(Uri.parse('https://wa.me/91$phone'), mode: LaunchMode.externalApplication),
        icon: const Icon(Icons.chat_outlined),
        label: Text('Partner support · $phone'),
      ),
      const SizedBox(height: 8),
      OutlinedButton(onPressed: () => showChangePasswordSheet(context, note: false), child: const Text('🔒 Change password')),
      const SizedBox(height: 8),
      OutlinedButton(
        style: OutlinedButton.styleFrom(foregroundColor: FP.danger, side: const BorderSide(color: FP.danger)),
        onPressed: () => showDeleteAccountSheet(context,
            warning: "This permanently deletes your partner account and personal details, and logs you out everywhere. This can't be undone. Finish any delivery in progress first."),
        child: const Text('🗑️ Delete account'),
      ),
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
