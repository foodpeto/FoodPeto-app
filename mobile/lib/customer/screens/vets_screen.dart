import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../common/widgets.dart';
import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/customer.dart';
import '../../routing/app_scope.dart';
import '../customer_controller.dart';
import '../widgets.dart';

/// Vet care (#/vets): partner vets for the pet's species, member price, call, consultation requests.
class VetsScreen extends StatelessWidget {
  const VetsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final db = AppScope.of(context).db;
    final c = CustomerScope.of(context);
    final p = c.pet(db.customers.first);
    final reqs = [...db.vetRequests]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final fitting = db.vets.where((v) => p == null || !v.specialties.any((s) => s == 'Dogs' || s == 'Cats') || v.specialties.contains(p.isCat ? 'Cats' : 'Dogs')).toList();
    return Scaffold(
      body: ListView(padding: EdgeInsets.zero, children: [
        GreenHeader(back: 'Account', eyebrow: 'Vet care', title: 'Trusted vets for ${p?.name ?? 'your pet'}', subtitle: 'FoodPeto partner clinics — with a discount for our pet parents.'),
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
                        Expanded(child: Text(r.vetName, style: FP.bold)),
                        FpBadge((kVetRequestStatus[r.status] ?? kVetRequestStatus['new']!).$1, tone: (kVetRequestStatus[r.status] ?? kVetRequestStatus['new']!).$2),
                      ]),
                      Text('${r.petSpecies == 'cat' ? '🐱' : '🐶'} ${r.petName} · ${kVetModes[r.mode] ?? ''} · ${fmtDate(r.createdAt)}', style: FP.small),
                    ]),
                  ),
                ),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
          child: fitting.isEmpty
              ? const FpCard(child: EmptyState(emoji: '🩺', text: 'Partner vets are coming soon to your area.'))
              : Column(children: [for (final v in fitting) Padding(padding: const EdgeInsets.only(bottom: 12), child: _VetCard(v))]),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 30),
          child: Text('Consultations are provided by the clinic, not FoodPeto. In an emergency, call the clinic directly.', textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: FP.inkFaint)),
        ),
        const SignOff('Healthy food, healthy paws. 🐾'),
      ]),
    );
  }
}

class _VetCard extends StatelessWidget {
  const _VetCard(this.v);
  final Vet v;
  @override
  Widget build(BuildContext context) {
    final price = (v.consultFee * (1 - v.discountPct / 100)).round();
    return FpCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Avatar('🩺', size: 48, bg: FP.sage, fontSize: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(v.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              Text('${v.clinic}${v.area.isNotEmpty ? ' · ${v.area}' : ''}', style: FP.small),
            ]),
          ),
          if (v.discountPct > 0) FpBadge('${v.discountPct}% off', tone: Tone.mustard),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 4, runSpacing: 4, children: [for (final s in v.specialties) FpBadge(s, tone: Tone.line)]),
        const SizedBox(height: 10),
        Text(v.modes.map((m) => kVetModes[m] ?? m).join(' · '), style: const TextStyle(fontSize: 13)),
        if (v.hours.isNotEmpty) Text('🕒 ${v.hours}', style: FP.small),
        const SizedBox(height: 10),
        Row(children: [
          const Text('Consultation ', style: FP.small),
          if (v.discountPct > 0) Text('${money(v.consultFee)} ', style: const TextStyle(decoration: TextDecoration.lineThrough, color: FP.inkFaint, fontSize: 13)),
          Text(money(price), style: FP.bold),
          const Spacer(),
          const Text('FoodPeto member price', style: FP.tiny),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          OutlinedButton.icon(onPressed: () => launchUrl(Uri.parse('tel:+91${v.phone}')), icon: const Icon(Icons.phone_outlined, size: 18), label: const Text('Call')),
          const SizedBox(width: 8),
          Expanded(child: FilledButton(onPressed: () => _requestSheet(context, v), child: const Text('Request consultation'))),
        ]),
      ]),
    );
  }
}

/// Consultation request (vetRequestSheet()).
Future<void> _requestSheet(BuildContext context, Vet v) {
  final db = AppScope.read(context).db;
  final c = CustomerScope.read(context);
  final me = db.customers.first;
  var petId = (c.pet(me) ?? me.pets.first).id;
  var mode = v.modes.isNotEmpty ? v.modes.first : 'clinic';
  final msg = TextEditingController(), time = TextEditingController();
  return showFpSheet(context, (ctx, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Request a consultation', style: FP.display(20)),
        const SizedBox(height: 2),
        Text('${v.name} · ${v.clinic} will call you on +91 ${me.phone} to confirm a time.', style: FP.small),
        const SizedBox(height: 12),
        const Text('For', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: FP.inkSoft)),
        const SizedBox(height: 6),
        PetChips(pets: me.pets, selectedId: petId, onSelect: (id) => set(() => petId = id)),
        const SizedBox(height: 12),
        const Text('Visit type', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: FP.inkSoft)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final m in v.modes) FpChip(kVetModes[m] ?? m, on: mode == m, onTap: () => set(() => mode = m))]),
        const SizedBox(height: 12),
        TextField(controller: msg, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: "What's it about? *", hintText: 'e.g. vaccination due, itchy skin, diet advice')),
        const SizedBox(height: 12),
        TextField(controller: time, decoration: const InputDecoration(labelText: 'Preferred time (optional)', hintText: 'e.g. Saturday morning')),
        const SizedBox(height: 14),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: () async {
            if (msg.text.trim().isEmpty) return toast(ctx, 'Tell the vet briefly what the visit is about');
            final ok = await runAction(ctx, () async {
              await AppScope.customer(ctx).requestVet(vetId: v.id, petId: petId, mode: mode, message: msg.text, preferred: time.text);
              return true;
            });
            if (ok == true && ctx.mounted) {
              Navigator.pop(ctx);
              toast(context, 'Request sent — the clinic will call you 🩺');
            }
          },
          child: const Text('Send request'),
        ),
      ]));
}
