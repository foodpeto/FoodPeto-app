import 'package:flutter/material.dart';

import '../../common/helpline.dart';
import '../../common/widgets.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../models/customer.dart';
import '../../routing/app_scope.dart';
import '../../services/api_client.dart';
import '../customer_controller.dart';

const _lostWhen = [(0, 'Just now'), (1, 'About an hour ago'), (3, 'A few hours ago'), (12, 'Earlier today / last night'), (24, 'Yesterday'), (48, '2+ days ago')];
const _lostStatus = {
  'open': ('Alert live', Tone.mustard),
  'found': ('Found 🎉', Tone.sage),
  'closed': ('Closed', Tone.line),
  'expired': ('Expired', Tone.line),
  'hidden': ('Under review', Tone.info),
};

/// Pet helpline (#/helpline): rescue contacts, the "tell us about your pet" alert form and missing pets near you.
class HelplineScreen extends StatefulWidget {
  const HelplineScreen({super.key});
  @override
  State<HelplineScreen> createState() => _HelplineScreenState();
}

class _HelplineScreenState extends State<HelplineScreen> {
  final _formKey = GlobalKey();
  final _nameFocus = FocusNode();
  final _name = TextEditingController(), _desc = TextEditingController(), _seen = TextEditingController(), _phone = TextEditingController();
  String _species = 'dog', _area = kAreas.first.name, _photo = '', _error = '';
  int _hoursAgo = 0;
  bool _busy = false, _uploading = false, _filled = false;
  ({String pet, String area, int alerted, String phone})? _done;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_filled) return;
    _filled = true;
    final db = AppScope.read(context).db;
    if (db.customers.isEmpty) return;
    final me = db.customers.first;
    _phone.text = me.phone;
    final a = CustomerScope.read(context).addr(me);
    if (a != null && kAreas.any((x) => x.name == a.area)) _area = a.area;
  }

  @override
  void dispose() {
    for (final c in [_name, _desc, _seen, _phone]) {
      c.dispose();
    }
    _nameFocus.dispose();
    super.dispose();
  }

  Future<void> _scrollToForm() async {
    final ctx = _formKey.currentContext;
    if (ctx != null) await Scrollable.ensureVisible(ctx); // jump straight to the form (works even where animations are throttled)
    if (_done == null && mounted) _nameFocus.requestFocus();
  }

  Future<void> _send() async {
    final phone = mobileDigits(_phone.text);
    final err = _name.text.trim().isEmpty
        ? 'Enter your pet\'s name'
        : _seen.text.trim().isEmpty
            ? 'Tell us where your pet was last seen'
            : !kIndianMobile.hasMatch(phone)
                ? 'Enter a valid 10-digit Indian mobile number'
                : '';
    if (err.isNotEmpty) return setState(() => _error = err);
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final r = await AppScope.customer(context).reportLostPet(
          petName: _name.text, species: _species, description: _desc.text, lastSeen: _seen.text, area: _area, hoursAgo: _hoursAgo, phone: phone, photo: _photo);
      if (!mounted) return;
      setState(() {
        _done = (pet: _name.text.trim(), area: '${r['area'] ?? _area}', alerted: (r['alerted'] as num?)?.toInt() ?? 0, phone: phone);
        _busy = false;
        _name.clear();
        _desc.clear();
        _seen.clear();
        _photo = '';
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToForm());
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  void _seenSheet(LostPet? p) => showSightingSheet(context, p, send: AppScope.customer(context).reportSighting);

  Future<void> _close(LostPet p, String status) async {
    if (status == 'closed' && !await confirmDialog(context, 'Remove this report? Riders will stop looking.', yes: 'Remove')) return;
    if (!mounted) return;
    final ok = await runAction(context, () async {
      await AppScope.customer(context).closeLostPet(p.id, status);
      return true;
    });
    if (ok == true && mounted) toast(context, status == 'found' ? 'So glad you found them! 🎉' : 'Report removed');
  }

  @override
  Widget build(BuildContext context) {
    final db = AppScope.of(context).db;
    final phone = db.settings.phone;
    final mine = db.lostPets.where((p) => p.mine).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final missing = db.lostPets.where((p) => !p.mine || p.status == 'open').toList()
      ..sort((a, b) {
        final byArea = (b.area == _area ? 1 : 0) - (a.area == _area ? 1 : 0);
        return byArea != 0 ? byArea : b.lastSeenAt.compareTo(a.lastSeenAt);
      });
    Widget section(String title, Widget child, {Key? key}) =>
        Padding(key: key, padding: const EdgeInsets.fromLTRB(16, 22, 16, 0), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [HelplineSectionTitle(title), child]));

    return Scaffold(
      backgroundColor: FP.warmWhite,
      body: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _Header(phone: phone, onReport: _scrollToForm, onSpotted: () => _seenSheet(null)),
          section('Dog rescue contacts', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            RescueContactsList(db.settings.rescueContacts),
            const SizedBox(height: 6),
            const Text('Independent rescue groups — tap to call.', style: FP.tiny),
          ])),
          if (mine.isNotEmpty) section('Your reports', Column(children: [for (final p in mine) _MyReport(p, onClose: (s) => _close(p, s))])),
          section('Tell us about your pet', _done != null ? _doneCard() : _form(), key: _formKey),
          section(
              'Missing near you',
              missing.isEmpty
                  ? const FpCard(color: FP.warmWhite, child: EmptyState(emoji: '🐾', text: 'No pets are reported missing right now.'))
                  : Column(children: [for (final p in missing) LostPetCard(p, onSeen: () => _seenSheet(p))])),
          section('What happens next', const HelplineSteps()),
          const SignOff('Every paw home. 🐾'),
        ]),
      ),
    );
  }

  Widget _doneCard() {
    final d = _done!;
    final alertText = d.alerted > 0
        ? 'Alert sent to ${d.alerted} rider${d.alerted == 1 ? '' : 's'} on duty in ${d.area}.'
        : 'No riders are on duty in ${d.area} right now — riders there will see your alert as soon as they open the app.';
    return Semantics(
      liveRegion: true,
      child: FpCard(
        color: FP.warmWhite,
        border: const BorderSide(color: FP.olive, width: 1.5),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(d.alerted > 0 ? '🔔' : '📋', style: const TextStyle(fontSize: 34)),
          const SizedBox(height: 4),
          Text('${d.pet} is now listed as missing', style: FP.display(20, color: FP.oliveInk)),
          const SizedBox(height: 6),
          Text('$alertText Our team has your report and will call you on +91 ${d.phone} if anyone spots ${d.pet}.', style: const TextStyle(fontSize: 13.5, color: FP.oliveInk)),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: () => setState(() => _done = null), style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48)), child: const Text('Report another pet')),
        ]),
      ),
    );
  }

  Widget _form() {
    InputDecoration deco(String label, {String? hint, String? prefix, String? helper}) => InputDecoration(
        labelText: label, hintText: hint, prefixText: prefix, helperText: helper, helperMaxLines: 2, filled: true, fillColor: FP.warmWhite, counterText: '',
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: FP.oliveLine)));
    void clearError() {
      if (_error.isNotEmpty) setState(() => _error = '');
    }

    return FpCard(
      color: FP.beige,
      border: const BorderSide(color: FP.beigeSoft),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(controller: _name, focusNode: _nameFocus, maxLength: 40, textCapitalization: TextCapitalization.words, onChanged: (_) => clearError(), decoration: deco('Pet\'s name *')),
        const SizedBox(height: 12),
        const Text('Type *', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: FP.oliveInk)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (k, l) in const [('dog', '🐶 Dog'), ('cat', '🐱 Cat'), ('other', '🐾 Other')])
            ChoiceChip(
              label: Text(l),
              selected: _species == k,
              onSelected: (_) => setState(() => _species = k),
              materialTapTargetSize: MaterialTapTargetSize.padded,
              selectedColor: FP.olive,
              backgroundColor: FP.warmWhite,
              side: const BorderSide(color: FP.oliveLine),
              labelStyle: TextStyle(fontWeight: FontWeight.w700, color: _species == k ? FP.warmWhite : FP.oliveInk),
              showCheckmark: false,
            ),
        ]),
        const SizedBox(height: 12),
        TextField(controller: _desc, maxLength: 300, decoration: deco('Description', hint: 'Breed, colour, collar, any marks')),
        const SizedBox(height: 12),
        TextField(controller: _seen, maxLength: 160, onChanged: (_) => clearError(), decoration: deco('Last seen at *', hint: 'e.g. Central Park gate 2, near the fountain')),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _area,
          isExpanded: true,
          decoration: deco('Area *'),
          items: [for (final a in kAreas) DropdownMenuItem(value: a.name, child: Text(a.name))],
          onChanged: (v) => setState(() => _area = v ?? _area),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          initialValue: _hoursAgo,
          isExpanded: true,
          decoration: deco('When'),
          items: [for (final (h, l) in _lostWhen) DropdownMenuItem(value: h, child: Text(l))],
          onChanged: (v) => _hoursAgo = v ?? 0,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          maxLength: 10,
          autofillHints: const [AutofillHints.telephoneNumberNational],
          onChanged: (_) => clearError(),
          decoration: deco('Mobile number *', prefix: '+91 ', helper: 'Only the FoodPeto team sees this — it\'s never shown publicly.'),
        ),
        const SizedBox(height: 12),
        const Text('Photo', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: FP.oliveInk)),
        const SizedBox(height: 6),
        HelplinePhotoField(
          photo: _photo,
          onChanged: (v) => setState(() => _photo = v),
          onBusy: (b) => setState(() => _uploading = b),
          onError: (m) => setState(() => _error = m),
        ),
        if (_error.isNotEmpty) HelplineError(_error),
        const SizedBox(height: 14),
        FilledButton(
          style: helplineButton().copyWith(minimumSize: const WidgetStatePropertyAll(Size.fromHeight(54))),
          onPressed: _busy || _uploading ? null : _send,
          child: Text(_busy ? 'Sending alert…' : '🔔 Send alert to nearby riders', textAlign: TextAlign.center),
        ),
      ]),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.phone, required this.onReport, required this.onSpotted});
  final String phone;
  final VoidCallback onReport, onSpotted;
  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 6, 16, 22),
        decoration: const BoxDecoration(color: FP.olive, borderRadius: BorderRadius.vertical(bottom: Radius.circular(28))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => Navigator.of(context).maybePop(),
              style: TextButton.styleFrom(foregroundColor: FP.beigeSoft, minimumSize: const Size(44, 44), padding: const EdgeInsets.only(right: 8)),
              icon: const Icon(Icons.chevron_left),
              label: const Text('Back', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
          const SizedBox(height: 6),
          Text('FOODPETO PET HELPLINE', style: FP.eyebrow.copyWith(color: FP.beigeSoft)),
          const SizedBox(height: 6),
          Semantics(header: true, child: Text('Lost a pet? Our riders can help look.', style: FP.display(MediaQuery.sizeOf(context).width < 360 ? 23 : 27, color: FP.warmWhite))),
          const SizedBox(height: 16),
          FilledButton(onPressed: onReport, style: helplineButton(bg: FP.beige, fg: FP.oliveInk), child: const Text('Report a missing pet')),
          const SizedBox(height: 10),
          FilledButton(onPressed: onSpotted, style: helplineButton(bg: Colors.transparent, fg: FP.warmWhite, border: FP.beigeSoft), child: const Text('I spotted a lost pet')),
          if (phone.isNotEmpty) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => callNumber(phone),
                style: TextButton.styleFrom(foregroundColor: FP.warmWhite, minimumSize: const Size(44, 44), padding: EdgeInsets.zero),
                icon: const Icon(Icons.phone_outlined, color: FP.beigeSoft, size: 20),
                label: Text.rich(TextSpan(children: [
                  const TextSpan(text: 'Helpline  ', style: TextStyle(color: FP.beigeSoft, fontWeight: FontWeight.w800)),
                  TextSpan(text: '+91 $phone', style: const TextStyle(fontWeight: FontWeight.w800, decoration: TextDecoration.underline, decorationColor: FP.warmWhite)),
                ])),
              ),
            ),
          ],
        ]),
      );
}

class _MyReport extends StatelessWidget {
  const _MyReport(this.p, {required this.onClose});
  final LostPet p;
  final ValueChanged<String> onClose;
  @override
  Widget build(BuildContext context) {
    final (label, tone) = _lostStatus[p.status] ?? _lostStatus['closed']!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: FpCard(
        color: FP.warmWhite,
        border: const BorderSide(color: FP.beigeSoft),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text('${kLostSpecies[p.species] ?? '🐾'} ${p.petName}', style: FP.bold)),
            FpBadge(label, tone: tone),
          ]),
          Text('${p.lastSeen}, ${p.area} · reported ${helplineAgo(p.createdAt)}${p.sightings > 0 ? ' · ${p.sightings} sighting${p.sightings == 1 ? '' : 's'}' : ''}', style: FP.small),
          if (p.status == 'open') ...[
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: FilledButton(onPressed: () => onClose('found'), style: helplineButton(), child: const Text('🎉 Mark as found', overflow: TextOverflow.ellipsis))),
              const SizedBox(width: 8),
              OutlinedButton(onPressed: () => onClose('closed'), style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48)), child: const Text('Remove')),
            ]),
          ],
        ]),
      ),
    );
  }
}
