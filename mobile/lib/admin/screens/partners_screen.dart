import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../common/widgets.dart';
import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/snapshot.dart';
import '../../routing/app_scope.dart';
import '../../services/api_client.dart';
import '../admin_logic.dart';

/// Delivery partners (Riders()): applications waiting for review, approved partners with today's trips and
/// on-duty switch, and paused / rejected partners. Approving, pausing, adding and password resets need a manager or owner.
class AdminPartnersScreen extends StatelessWidget {
  const AdminPartnersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context);
    final db = repo.db;
    final manager = isManager(db);
    final apps = db.riders.where((r) => r.status == 'pending').toList();
    final approved = db.riders.where((r) => r.status == 'approved').toList();
    final inactive = db.riders.where((r) => r.status == 'rejected' || r.status == 'suspended').toList();

    return RefreshIndicator(
      onRefresh: () => repo.refresh().catchError((_) {}),
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 30), children: [
        if (apps.isNotEmpty) ...[
          SectionHeader(title: '📝 Applications waiting (${apps.length})', size: 19),
          for (final r in apps) Padding(padding: const EdgeInsets.only(bottom: 10), child: _ApplicationCard(r: r, manager: manager)),
          const SizedBox(height: 14),
        ],
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: SectionHeader(title: 'Partners (${approved.length})', size: 19)),
          if (manager)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                onPressed: () => _addPartner(context),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add partner'),
              ),
            ),
        ]),
        const Text('Partners log in to the FoodPeto app with their email and password. New partners can apply from the app, or you can add them here.', style: FP.tiny),
        const SizedBox(height: 12),
        if (approved.isEmpty) const EmptyState(emoji: '🛵', title: 'No partners yet', text: 'Approved delivery partners show up here.'),
        for (final r in approved) Padding(padding: const EdgeInsets.only(bottom: 10), child: _PartnerCard(r: r, db: db, manager: manager)),
        if (inactive.isNotEmpty) ...[
          const SizedBox(height: 14),
          const SectionHeader(title: 'Paused & rejected', size: 19),
          FpCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(children: [
              for (var i = 0; i < inactive.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                _InactiveRow(r: inactive[i], manager: manager),
              ],
            ]),
          ),
        ],
      ]),
    );
  }
}

Widget _kv(String k, Widget v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      // Label left, value right (.kv: space-between).
      child: Row(children: [
        Text(k, style: const TextStyle(color: FP.inkSoft, fontSize: 14)),
        const SizedBox(width: 12),
        Expanded(child: Align(alignment: Alignment.centerRight, child: v)),
      ]),
    );

class _ApplicationCard extends StatelessWidget {
  const _ApplicationCard({required this.r, required this.manager});
  final Rider r;
  final bool manager;
  @override
  Widget build(BuildContext context) => FpCard(
        border: const BorderSide(color: FP.mustard, width: 1.5),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Avatar(initial(r.name), bg: FP.mustard),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.name, style: FP.bold),
                Text(r.email, style: FP.small, overflow: TextOverflow.ellipsis),
              ]),
            ),
            const FpBadge('New application', tone: Tone.mustard),
          ]),
          const Divider(),
          _kv('Mobile', Text('+91 ${r.phone}')),
          _kv('Vehicle', Text(r.vehicle, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
          _kv('Licence', Text(r.licence == null || r.licence!.isEmpty ? '—' : r.licence!)),
          _kv('Preferred area', Text(r.area == null || r.area!.isEmpty ? '—' : r.area!)),
          _kv('Applied', Text(r.appliedAt == null ? '—' : timeAgo(r.appliedAt!))),
          const SizedBox(height: 10),
          if (manager)
            Row(children: [
              Expanded(child: FilledButton(onPressed: () => setPartnerStatus(context, r, 'approved'), child: const Text('✓ Approve'))),
              const SizedBox(width: 8),
              _DangerButton(label: 'Reject', onPressed: () => setPartnerStatus(context, r, 'rejected')),
            ])
          else
            const Text('A manager or owner can approve this.', style: FP.tiny),
        ]),
      );
}

class _PartnerCard extends StatelessWidget {
  const _PartnerCard({required this.r, required this.db, required this.manager});
  final Rider r;
  final Snapshot db;
  final bool manager;
  @override
  Widget build(BuildContext context) {
    final active = db.orders.where((o) => o.riderId == r.id && kActiveStatuses.contains(o.status)).firstOrNull;
    final done = db.orders.where((o) => o.riderId == r.id && o.status == 'delivered').toList();
    final today = done.where((o) => isToday(o.lastAt)).toList();
    final (stLabel, stColor) = active != null ? ('On a delivery', FP.mustard) : r.online ? ('Online · idle', FP.veg) : ('Offline', FP.inkFaint);
    return FpCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Avatar(initial(r.name)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.name, style: FP.bold),
              Text('+91 ${r.phone}', style: FP.small),
            ]),
          ),
          Container(width: 9, height: 9, decoration: BoxDecoration(color: stColor, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(stLabel, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        ]),
        const Divider(),
        _kv('Vehicle', Text(r.vehicle, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
        _kv('Today', Text('${today.length} trips · ${money(today.fold(0, (a, o) => a + o.pay))}', style: FP.bold)),
        _kv('All time', Text('${done.length} trips', style: FP.bold)),
        _kv('Rating', Text('${r.rating} ★', style: FP.bold)),
        if (active != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(vertical: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: FP.mustardSoft, borderRadius: BorderRadius.circular(12)),
            child: Text('#${active.id} → ${active.address.area} · ${statusOf(active.status).short}',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: FP.mustardDeep)),
          ),
        _kv('Login', r.hasLogin ? Text(r.email, textAlign: TextAlign.right, style: const TextStyle(fontSize: 13)) : const FpBadge('No login', tone: Tone.line)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
            onPressed: () => runAction(context, () => AppScope.admin(context).setRiderOnline(r.id, !r.online)),
            child: Text(r.online ? 'Set offline' : 'Set online'),
          ),
          if (manager && r.hasLogin)
            OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)), onPressed: () => _resetPassword(context, r), child: const Text('Reset password')),
          if (manager)
            OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)), onPressed: () => setPartnerStatus(context, r, 'suspended'), child: const Text('Pause')),
        ]),
      ]),
    );
  }
}

class _InactiveRow extends StatelessWidget {
  const _InactiveRow({required this.r, required this.manager});
  final Rider r;
  final bool manager;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.name, style: FP.bold),
              Text('${r.email} · +91 ${r.phone}', style: FP.tiny.copyWith(color: FP.inkFaint)),
              const SizedBox(height: 4),
              FpBadge(r.status, tone: r.status == 'rejected' ? Tone.danger : Tone.mustard),
              if (r.statusReason != null && r.statusReason!.isNotEmpty)
                Padding(padding: const EdgeInsets.only(top: 3), child: Text(r.statusReason!, style: FP.tiny.copyWith(color: FP.inkFaint))),
            ]),
          ),
          if (manager)
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38)),
              onPressed: () => setPartnerStatus(context, r, 'approved'),
              child: Text(r.status == 'rejected' ? 'Approve' : 'Reactivate'),
            ),
        ]),
      );
}

class _DangerButton extends StatelessWidget {
  const _DangerButton({required this.label, required this.onPressed});
  final String label;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => OutlinedButton(
        style: OutlinedButton.styleFrom(foregroundColor: FP.danger, side: const BorderSide(color: FP.danger, width: 1.5)),
        onPressed: onPressed,
        child: Text(label),
      );
}

// ---------------- actions ----------------

/// A['rider-status']: approve right away; reject / pause first asks for a reason (shown to the partner).
Future<void> setPartnerStatus(BuildContext context, Rider r, String status) async {
  var reason = '';
  if (status != 'approved') {
    final v = await _askReason(context, status == 'rejected' ? 'Reason for rejecting ${r.name} (shown to them):' : 'Reason for pausing ${r.name} (shown to them):');
    if (v == null) return;
    reason = v;
  }
  if (!context.mounted) return;
  final ok = await runAction(context, () async {
    await AppScope.admin(context).setRiderStatus(r.id, status, reason);
    return true;
  });
  if (ok == true && context.mounted) {
    toast(context, status == 'approved' ? '${r.name} approved — they can go on duty now 🎉' : status == 'rejected' ? 'Application rejected' : 'Partner paused');
  }
}

Future<String?> _askReason(BuildContext context, String title) {
  final c = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (d) => AlertDialog(
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        TextField(controller: c, autofocus: true, maxLength: 200, maxLines: 2, minLines: 1, decoration: const InputDecoration(counterText: '')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('OK')),
      ],
    ),
  ).whenComplete(() => Future.delayed(const Duration(milliseconds: 400), c.dispose));
}

Future<void> _resetPassword(BuildContext context, Rider r) async {
  if (!await confirmDialog(context, "Reset the password for ${r.name}? They'll be signed out and must use the temporary password.", yes: 'Reset')) return;
  if (!context.mounted) return;
  final res = await runAction(context, () => AppScope.admin(context).resetRiderPassword(r.id));
  if (res != null && context.mounted) showTempPassword(context, 'Password reset', '${res['email']}', '${res['tempPassword']}', r.name);
}

/// showTemp(): the one-time temporary password, with a copy button.
Future<void> showTempPassword(BuildContext context, String title, String email, String temp, String who) => showFpSheet<void>(context, (c, _) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: FP.display(22)),
        const SizedBox(height: 6),
        Text("Share these with $who privately. They'll be asked to choose their own password at first login. This password is shown only once.", style: FP.small),
        const SizedBox(height: 14),
        FpCard(
          padding: const EdgeInsets.all(14),
          child: Column(children: [
            _kv('Email', Text(email, textAlign: TextAlign.right, style: FP.bold)),
            _kv('Temporary password', SelectableText(temp, style: const TextStyle(fontFamily: 'monospace', fontSize: 17, fontWeight: FontWeight.w800))),
          ]),
        ),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: 'Email: $email\nTemporary password: $temp'));
                if (c.mounted) toast(c, 'Copied ✓');
              },
              child: const Text('Copy'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Done'))),
        ]),
      ]);
    });

/// riderModal(): add an approved partner with a temporary password.
Future<void> _addPartner(BuildContext context) async {
  final name = TextEditingController(), email = TextEditingController(), phone = TextEditingController();
  final vehicle = TextEditingController(), licence = TextEditingController();
  var busy = false;
  Map<String, dynamic>? created;
  String? who;
  await showFpSheet<void>(context, (c, setSheet) {
    Widget field(TextEditingController ctl, String label, {String? hint, TextInputType? type, int? max, TextCapitalization caps = TextCapitalization.none}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            controller: ctl,
            keyboardType: type,
            maxLength: max,
            textCapitalization: caps,
            decoration: InputDecoration(labelText: label, hintText: hint, counterText: ''),
          ),
        );
    Future<void> submit() async {
      if (name.text.trim().isEmpty) return toast(c, 'Name is required');
      if (email.text.trim().isEmpty) return toast(c, 'Enter a valid email address');
      setSheet(() => busy = true);
      try {
        created = await AppScope.admin(c).addRider({
          'name': name.text.trim(), 'email': email.text.trim(), 'phone': phone.text.trim(),
          'vehicle': vehicle.text.trim(), 'licence': licence.text.trim(),
        });
        who = name.text.trim();
        if (c.mounted) Navigator.pop(c);
      } on ApiException catch (e) {
        if (c.mounted) toast(c, e.message, ms: 3200);
        setSheet(() => busy = false);
      }
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Add delivery partner', style: FP.display(22)),
      const SizedBox(height: 14),
      field(name, 'Full name *', caps: TextCapitalization.words),
      field(email, 'Email *', hint: 'Used to log in', type: TextInputType.emailAddress),
      field(phone, 'Mobile number *', hint: '10 digits', type: TextInputType.phone, max: 10),
      field(vehicle, 'Vehicle', hint: 'e.g. Honda Activa · RJ14 AB 1234'),
      field(licence, 'Driving licence no.', caps: TextCapitalization.characters),
      const Text("You'll get a temporary password to share with them. They're approved straight away.", style: FP.small),
      const SizedBox(height: 16),
      FilledButton(onPressed: busy ? null : submit, child: Text(busy ? 'Please wait…' : 'Add partner')),
    ]);
  });
  // Dispose once the sheet's closing animation has finished with the fields.
  Future.delayed(const Duration(milliseconds: 600), () {
    for (final t in [name, email, phone, vehicle, licence]) {
      t.dispose();
    }
  });
  final r = created;
  if (r != null && context.mounted) await showTempPassword(context, 'Partner added', '${r['email']}', '${r['tempPassword']}', who ?? 'them');
}
