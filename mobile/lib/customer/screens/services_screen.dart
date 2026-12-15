import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../common/widgets.dart';
import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/customer.dart';
import '../../models/snapshot.dart';
import '../../routing/app_scope.dart';
import '../customer_controller.dart';
import '../widgets.dart';

/// Labels for the two customer-facing partner types (web/customer/app.js SVC).
class ServiceKind {
  const ServiceKind._(this.id, {required this.label, required this.title, required this.emoji, required this.heading, required this.subtitle,
      required this.modes, required this.modeLabel, required this.feeLabel, required this.cta, required this.sheetTitle, required this.hint,
      required this.none, required this.disclaimer});
  final String id, label, title, emoji, subtitle, modeLabel, feeLabel, cta, sheetTitle, hint, none, disclaimer;
  final String Function(String pet) heading;
  final Map<String, String> modes;

  List<ServicePartner> partners(Snapshot db) => id == 'groomer' ? db.groomers : db.trainers;

  static final groomer = ServiceKind._('groomer',
      label: 'groomer', title: 'Pet groomers', emoji: '✂️', heading: (n) => 'Pamper $n with a groom',
      subtitle: 'FoodPeto partner groomers — with a discount for our pet parents.',
      modes: const {'spa': '💈 At spa / salon', 'home': '🏠 Home grooming', 'van': '🚐 Mobile van'}, modeLabel: 'Grooming at',
      feeLabel: 'Grooming from ', cta: 'Book grooming', sheetTitle: 'Book a grooming session', hint: 'e.g. full bath & haircut, nail trim, tick treatment',
      none: 'Partner groomers are coming soon to your area.', disclaimer: 'Grooming is provided by the groomer, not FoodPeto. Tell them about any skin conditions or allergies.');

  static final trainer = ServiceKind._('trainer',
      label: 'trainer', title: 'Pet trainers', emoji: '🦮', heading: (n) => 'Expert trainers for $n',
      subtitle: 'FoodPeto partner trainers — with a discount for our pet parents.',
      modes: const {'center': '🏟️ At training center', 'home': '🏠 Home training', 'online': '📹 Online session'}, modeLabel: 'Session type',
      feeLabel: 'Per session ', cta: 'Book training', sheetTitle: 'Book a training session', hint: 'e.g. puppy basics, leash pulling, barking at guests',
      none: 'Partner trainers are coming soon to your area.', disclaimer: 'Training is provided by the trainer, not FoodPeto.');
}

/// Pet groomers (#/groomers) and pet trainers (#/trainers): partners for the pet's species, member price, call, booking requests.
class ServicesScreen extends StatelessWidget {
  const ServicesScreen(this.kind, {super.key});
  final ServiceKind kind;

  @override
  Widget build(BuildContext context) {
    final db = AppScope.of(context).db;
    final c = CustomerScope.of(context);
    final p = c.pet(db.customers.first);
    final reqs = db.serviceRequests.where((r) => r.kind == kind.id).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final fitting = kind.partners(db).where((v) => p == null || !v.specialties.any((s) => s == 'Dogs' || s == 'Cats') || v.specialties.contains(p.isCat ? 'Cats' : 'Dogs')).toList();
    return Scaffold(
      body: ListView(padding: EdgeInsets.zero, children: [
        GreenHeader(back: 'Account', eyebrow: kind.title, title: kind.heading(p?.name ?? 'your pet'), subtitle: kind.subtitle),
        if (reqs.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SectionHeader(title: 'Your requests', size: 19),
              for (final r in reqs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: FpCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(r.partnerName, style: FP.bold)),
                        FpBadge((kServiceRequestStatus[r.status] ?? kServiceRequestStatus['new']!).$1, tone: (kServiceRequestStatus[r.status] ?? kServiceRequestStatus['new']!).$2),
                      ]),
                      Text('${r.petSpecies == 'cat' ? '🐱' : '🐶'} ${r.petName} · ${kind.modes[r.mode] ?? ''} · ${fmtDate(r.createdAt)}', style: FP.small),
                    ]),
                  ),
                ),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
          child: fitting.isEmpty
              ? FpCard(child: EmptyState(emoji: kind.emoji, text: kind.none))
              : Column(children: [for (final v in fitting) Padding(padding: const EdgeInsets.only(bottom: 12), child: _PartnerCard(kind, v))]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 30),
          child: Text(kind.disclaimer, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, color: FP.inkFaint)),
        ),
        const SignOff('Happy paws. 🐾'),
      ]),
    );
  }
}

class _PartnerCard extends StatelessWidget {
  const _PartnerCard(this.kind, this.v);
  final ServiceKind kind;
  final ServicePartner v;
  @override
  Widget build(BuildContext context) {
    final price = (v.fee * (1 - v.discountPct / 100)).round();
    final yrs = '${v.experienceYears} yr${v.experienceYears == 1 ? '' : 's'} experience';
    return FpCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Avatar(kind.emoji, size: 48, bg: FP.sage, fontSize: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(v.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              Text('$yrs${v.area.isNotEmpty ? ' · ${v.area}' : ''}', style: FP.small),
            ]),
          ),
          if (v.discountPct > 0) FpBadge('${v.discountPct}% off', tone: Tone.mustard),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 4, runSpacing: 4, children: [for (final s in v.specialties) FpBadge(s, tone: Tone.line)]),
        const SizedBox(height: 10),
        Text(v.modes.map((m) => kind.modes[m] ?? m).join(' · '), style: const TextStyle(fontSize: 13)),
        if (v.address.isNotEmpty) Text('📍 ${v.address}', style: FP.small),
        if (v.hours.isNotEmpty) Text('🕒 ${v.hours}', style: FP.small),
        const SizedBox(height: 10),
        Row(children: [
          Text(kind.feeLabel, style: FP.small),
          if (v.discountPct > 0) Text('${money(v.fee)} ', style: const TextStyle(decoration: TextDecoration.lineThrough, color: FP.inkFaint, fontSize: 13)),
          Text(money(price), style: FP.bold),
          const Spacer(),
          const Text('FoodPeto member price', style: FP.tiny),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          OutlinedButton.icon(onPressed: () => launchUrl(Uri.parse('tel:+91${v.phone}')), icon: const Icon(Icons.phone_outlined, size: 18), label: const Text('Call')),
          const SizedBox(width: 8),
          Expanded(child: FilledButton(onPressed: () => _requestSheet(context, kind, v), child: Text(kind.cta))),
        ]),
      ]),
    );
  }
}

/// Booking request (serviceRequestSheet()).
Future<void> _requestSheet(BuildContext context, ServiceKind kind, ServicePartner v) {
  final db = AppScope.read(context).db;
  final c = CustomerScope.read(context);
  final me = db.customers.first;
  var petId = (c.pet(me) ?? me.pets.first).id;
  var mode = v.modes.isNotEmpty ? v.modes.first : kind.modes.keys.first;
  final msg = TextEditingController(), time = TextEditingController();
  return showFpSheet(context, (ctx, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(kind.sheetTitle, style: FP.display(20)),
        const SizedBox(height: 2),
        Text('${v.name} will call you on +91 ${me.phone} to confirm a time.', style: FP.small),
        const SizedBox(height: 12),
        const Text('For', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: FP.inkSoft)),
        const SizedBox(height: 6),
        PetChips(pets: me.pets, selectedId: petId, onSelect: (id) => set(() => petId = id)),
        const SizedBox(height: 12),
        Text(kind.modeLabel, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: FP.inkSoft)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final m in v.modes) FpChip(kind.modes[m] ?? m, on: mode == m, onTap: () => set(() => mode = m))]),
        const SizedBox(height: 12),
        TextField(controller: msg, minLines: 2, maxLines: 4, decoration: InputDecoration(labelText: 'What do you need? *', hintText: kind.hint)),
        const SizedBox(height: 12),
        TextField(controller: time, decoration: const InputDecoration(labelText: 'Preferred time (optional)', hintText: 'e.g. Sunday morning')),
        const SizedBox(height: 14),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: () async {
            if (msg.text.trim().isEmpty) return toast(ctx, 'Tell the ${kind.label} briefly what you need');
            final ok = await runAction(ctx, () async {
              await AppScope.customer(ctx).requestService(kind: kind.id, partnerId: v.id, petId: petId, mode: mode, message: msg.text, preferred: time.text);
              return true;
            });
            if (ok == true && ctx.mounted) {
              Navigator.pop(ctx);
              toast(context, 'Request sent — the ${kind.label} will call you ${kind.emoji}');
            }
          },
          child: const Text('Send request'),
        ),
      ]));
}
