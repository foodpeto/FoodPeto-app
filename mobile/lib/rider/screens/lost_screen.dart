import 'package:flutter/material.dart';

import '../../common/helpline.dart';
import '../../common/widgets.dart';
import '../../core/theme.dart';
import '../../models/customer.dart';
import '../../routing/app_scope.dart';
import '../rider_logic.dart';

/// Lost pets, newest in the partner's own area first.
List<LostPet> riderLostPets(BuildContext context) {
  final list = AppScope.of(context).db.lostPets.toList()
    ..sort((a, b) => a.near != b.near ? (b.near ? 1 : -1) : b.createdAt.compareTo(a.createdAt));
  return list;
}

void riderSeenSheet(BuildContext context, LostPet? p) => showSightingSheet(context, p, send: AppScope.rider(context).reportSighting);

void openRiderLostPets(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RiderLostScreen()));

/// Home-screen block: up to 3 alerts in the partner's area (1 during a delivery), or a pointer to the others.
class RiderLostAlerts extends StatelessWidget {
  const RiderLostAlerts({super.key, this.compact = false});
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final all = riderLostPets(context);
    if (all.isEmpty) return const SizedBox.shrink();
    final near = all.where((p) => p.near).take(compact ? 1 : 3).toList();
    final area = riderMe(AppScope.of(context).db)?.area ?? '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('🐾 Lost pets${near.isNotEmpty && area.isNotEmpty ? ' in $area' : ''}', style: FP.display(19))),
          TextButton(onPressed: () => openRiderLostPets(context), style: TextButton.styleFrom(minimumSize: const Size(44, 44)), child: Text('See all (${all.length})')),
        ]),
        const SizedBox(height: 6),
        if (near.isNotEmpty)
          for (final p in near) LostPetCard(p, onSeen: () => riderSeenSheet(context, p))
        else
          FpCard(
            color: FP.beige,
            onTap: () => openRiderLostPets(context),
            child: Text('${all.length} pet${all.length == 1 ? ' is' : 's are'} missing in other areas — keep an eye out.', style: const TextStyle(color: FP.oliveInk)),
          ),
      ]),
    );
  }
}

class RiderLostScreen extends StatelessWidget {
  const RiderLostScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final all = riderLostPets(context);
    return Scaffold(
      backgroundColor: FP.warmWhite,
      body: ListView(padding: EdgeInsets.zero, children: [
        Container(
          padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 6, 16, 22),
          decoration: const BoxDecoration(color: FP.olive, borderRadius: BorderRadius.vertical(bottom: Radius.circular(28))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).maybePop(),
                style: TextButton.styleFrom(foregroundColor: FP.beigeSoft, minimumSize: const Size(44, 44), padding: const EdgeInsets.only(right: 8)),
                icon: const Icon(Icons.chevron_left),
                label: const Text('Home', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
            Text('FOODPETO PET HELPLINE', style: FP.eyebrow.copyWith(color: FP.beigeSoft)),
            const SizedBox(height: 6),
            Text('Help bring them home', style: FP.display(26, color: FP.warmWhite)),
            const SizedBox(height: 6),
            Text('If you see one of these pets on your route, tap Seen and share where. Our team calls the owner — never approach a scared animal.',
                style: TextStyle(fontSize: 13, color: FP.warmWhite.withValues(alpha: .85))),
            const SizedBox(height: 14),
            FilledButton(onPressed: () => riderSeenSheet(context, null), style: helplineButton(bg: FP.beige, fg: FP.oliveInk), child: const Text('I spotted a lost pet')),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
          child: all.isEmpty
              ? const FpCard(color: FP.warmWhite, child: EmptyState(emoji: '🐾', text: 'No pets are reported missing right now.'))
              : Column(children: [for (final p in all) LostPetCard(p, onSeen: () => riderSeenSheet(context, p))]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 30),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [const HelplineSectionTitle('Dog rescue contacts'), RescueContactsList(AppScope.of(context).db.settings.rescueContacts)]),
        ),
      ]),
    );
  }
}
