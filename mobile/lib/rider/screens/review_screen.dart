import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../common/widgets.dart';
import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/snapshot.dart';
import '../../routing/app_scope.dart';

/// Shown while the partner application is pending, rejected or suspended (Review()).
/// Updates by itself when the admin approves (live refresh).
class ReviewScreen extends StatelessWidget {
  const ReviewScreen({super.key, required this.rider});
  final Rider rider;

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context);
    final phone = repo.db.settings.phone;
    final (emoji, title, body, tone, badge) = switch (rider.status) {
      'pending' => ('📝', 'Application under review',
          "Thanks for applying! Our team checks your details and licence, usually within 24–48 hours. This page updates automatically once you're approved.", Tone.mustard, 'Under review'),
      'rejected' => ('🙏', 'Application not approved', "We couldn't approve your application this time.", Tone.danger, 'Not approved'),
      _ => ('⏸️', 'Account paused', 'Your partner account is paused. Please contact FoodPeto support.', Tone.danger, 'Paused'),
    };
    return Scaffold(
      body: ListView(padding: EdgeInsets.zero, children: [
        Container(
          color: FP.pineDeep,
          padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 14, 16, 18),
          child: const Align(alignment: Alignment.centerLeft, child: Logo(suffix: 'Partner', light: true, size: 18)),
        ),
        OfflineBanner(online: repo.online, text: 'Reconnecting…'),
        EmptyState(emoji: emoji, title: title, text: body),
        if (rider.statusReason != null && rider.statusReason!.isNotEmpty)
          Padding(padding: const EdgeInsets.symmetric(horizontal: 28), child: Text.rich(TextSpan(children: [const TextSpan(text: 'Reason: ', style: FP.bold), TextSpan(text: rider.statusReason)]), textAlign: TextAlign.center)),
        Padding(
          padding: const EdgeInsets.all(16),
          child: FpCard(
            child: Column(children: [
              Row(children: [Expanded(child: Text(rider.name, style: FP.bold)), FpBadge(badge, tone: tone)]),
              const Divider(),
              Kv('Email', rider.email, kWidget: const Text('Email', style: TextStyle(color: FP.inkSoft))),
              Kv('Mobile', '+91 ${rider.phone}', kWidget: const Text('Mobile', style: TextStyle(color: FP.inkSoft))),
              Kv('Vehicle', rider.vehicle, kWidget: const Text('Vehicle', style: TextStyle(color: FP.inkSoft))),
              if (rider.licence != null && rider.licence!.isNotEmpty) Kv('Licence', rider.licence!, kWidget: const Text('Licence', style: TextStyle(color: FP.inkSoft))),
              if (rider.appliedAt != null) Kv('Applied', fmtDay(rider.appliedAt!), kWidget: const Text('Applied', style: TextStyle(color: FP.inkSoft))),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: FP.whatsapp),
              onPressed: () => launchUrl(
                Uri.parse('https://wa.me/91$phone?text=${Uri.encodeComponent('Hi FoodPeto, about my partner application (${rider.email.isNotEmpty ? rider.email : rider.phone})')}'),
                mode: LaunchMode.externalApplication,
              ),
              icon: const Icon(Icons.chat_outlined),
              label: const Text('Contact support'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: repo.logout, icon: const Icon(Icons.logout), label: const Text('Log out')),
          ]),
        ),
      ]),
    );
  }
}
