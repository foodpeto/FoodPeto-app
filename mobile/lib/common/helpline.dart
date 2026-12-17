// Pet helpline pieces shared by the customer and partner apps (web/shared/helpline.js):
// rescue contacts, missing-pet cards, "what happens next", photo picker and the sighting form.
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/constants.dart';
import '../core/theme.dart';
import '../models/catalog.dart';
import '../models/customer.dart';
import '../routing/app_scope.dart';
import '../services/api_client.dart';
import 'widgets.dart';

const kLostSpecies = {'dog': '🐶', 'cat': '🐱', 'other': '🐾'};
final kIndianMobile = RegExp(r'^[6-9]\d{9}$');

/// Digits only, without a leading +91 / 91.
String mobileDigits(String v) {
  final d = v.replaceAll(RegExp(r'\D'), '');
  return d.length == 12 && d.startsWith('91') ? d.substring(2) : d;
}

String helplineAgo(int ts) {
  final m = ((DateTime.now().millisecondsSinceEpoch - ts) / 60000).round().clamp(0, 1 << 31);
  if (m < 60) return m < 2 ? 'just now' : '$m min ago';
  final h = (m / 60).round();
  if (h < 24) return '$h h ago';
  final d = (h / 24).round();
  return '$d day${d == 1 ? '' : 's'} ago';
}

Future<void> _open(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
void callNumber(String phone) => _open('tel:+91$phone');

/// Big, 44+ px tall helpline button.
ButtonStyle helplineButton({Color bg = FP.olive, Color fg = FP.warmWhite, Color? border}) => FilledButton.styleFrom(
      backgroundColor: bg,
      foregroundColor: fg,
      minimumSize: const Size(64, 48),
      textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, fontFamily: FP.body),
      shape: StadiumBorder(side: border == null ? BorderSide.none : BorderSide(color: border, width: 1.5)),
    );

class HelplineSectionTitle extends StatelessWidget {
  const HelplineSectionTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(text, style: FP.display(20, color: FP.oliveInk)));
}

// ---------------- rescue contacts ----------------
class RescueContactsList extends StatelessWidget {
  const RescueContactsList(this.contacts, {super.key});
  final List<RescueContact> contacts;
  @override
  Widget build(BuildContext context) {
    if (contacts.isEmpty) return const FpCard(color: FP.warmWhite, child: Text('No rescue contacts yet — call the helpline above.', style: FP.small));
    return FpCard(
      color: FP.warmWhite,
      border: const BorderSide(color: FP.beigeSoft),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      child: Column(children: [
        for (final (i, c) in contacts.indexed) ...[
          if (i > 0) const Divider(height: 1, color: FP.beige),
          Semantics(
            button: true,
            label: '${c.whatsapp ? 'WhatsApp' : 'Call'} ${c.name}, +91 ${c.phone}',
            excludeSemantics: true,
            child: InkWell(
              onTap: () => c.whatsapp ? _open('https://wa.me/91${c.phone}') : callNumber(c.phone),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 60),
                child: Row(children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: FP.beige,
                    child: Icon(c.whatsapp ? Icons.chat_outlined : Icons.phone_outlined, color: c.whatsapp ? FP.whatsapp : FP.olive, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(c.name, style: const TextStyle(fontWeight: FontWeight.w800, color: FP.oliveInk)),
                        Text('+91 ${c.phone}${c.whatsapp ? ' · WhatsApp call' : ''}', style: FP.small),
                      ]),
                    ),
                  ),
                  Container(
                    constraints: const BoxConstraints(minWidth: 58, minHeight: 36),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: ShapeDecoration(shape: StadiumBorder(side: BorderSide(color: FP.oliveLine, width: 1.5))),
                    child: Text(c.whatsapp ? 'Chat' : 'Call', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: FP.olive)),
                  ),
                ]),
              ),
            ),
          ),
        ],
      ]),
    );
  }
}

// ---------------- missing-pet card ----------------
class LostPetPhoto extends StatelessWidget {
  const LostPetPhoto(this.pet, {super.key, this.size = 84});
  final LostPet pet;
  final double size;
  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: FP.beige, borderRadius: BorderRadius.circular(14)),
      child: Text(kLostSpecies[pet.species] ?? '🐾', style: TextStyle(fontSize: size * .45)),
    );
    if (pet.photo.isEmpty) return placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Image.network(AppScope.read(context).photoUrl(pet.photo), width: size, height: size, fit: BoxFit.cover,
          semanticLabel: 'Photo of ${pet.petName}', errorBuilder: (_, _, _) => placeholder),
    );
  }
}

class LostPetCard extends StatelessWidget {
  const LostPetCard(this.pet, {super.key, this.onSeen});
  final LostPet pet;
  final VoidCallback? onSeen;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: FpCard(
          color: FP.warmWhite,
          border: const BorderSide(color: FP.beigeSoft),
          padding: const EdgeInsets.all(12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            LostPetPhoto(pet),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(pet.petName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: FP.oliveInk))),
                  if (pet.mine) const FpBadge('Your report', tone: Tone.mustard) else if (pet.near) const FpBadge('Your area', tone: Tone.mustard),
                ]),
                if (pet.description.isNotEmpty) Text(pet.description, style: const TextStyle(fontSize: 13, color: FP.oliveInk)),
                Text('📍 ${pet.lastSeen}, ${pet.area}', style: FP.small),
                Text('🕒 Last seen ${helplineAgo(pet.lastSeenAt)}${pet.sightings > 0 ? ' · ${pet.sightings} sighting${pet.sightings == 1 ? '' : 's'}' : ''}', style: FP.tiny),
                if (onSeen != null && !pet.mine) ...[
                  const SizedBox(height: 8),
                  FilledButton.icon(onPressed: onSeen, style: helplineButton(), icon: const Text('👀'), label: const Text('Seen')),
                ],
              ]),
            ),
          ]),
        ),
      );
}

class HelplineSteps extends StatelessWidget {
  const HelplineSteps({super.key});
  static const _steps = [
    ('🔔', 'Riders near the last-seen spot get your alert.'),
    ('📍', 'A rider who sees your pet shares the location.'),
    ('📞', 'Our team calls you so you can go to your pet.'),
  ];
  @override
  Widget build(BuildContext context) => FpCard(
        color: FP.beige,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: Column(children: [
          for (final (i, (icon, text)) in _steps.indexed) ...[
            if (i > 0) const Divider(height: 1, color: FP.beigeSoft),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Row(children: [
                CircleAvatar(radius: 14, backgroundColor: FP.olive, child: Text('${i + 1}', style: const TextStyle(color: FP.warmWhite, fontWeight: FontWeight.w900, fontSize: 13))),
                const SizedBox(width: 12),
                Expanded(child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700, color: FP.oliveInk)))),
                ExcludeSemantics(child: Text(icon)),
              ]),
            ),
          ],
        ]),
      );
}

// ---------------- photo picker ----------------
/// "Add a photo" → camera or gallery, shrunk on the phone to ≤1024 px JPEG, uploaded straight away.
/// Reports the uploaded file name through [onChanged] ('' when removed) and upload progress through [onBusy].
class HelplinePhotoField extends StatefulWidget {
  const HelplinePhotoField({super.key, required this.photo, required this.onChanged, this.onBusy, this.onError});
  final String photo;
  final ValueChanged<String> onChanged;
  final ValueChanged<bool>? onBusy;
  final ValueChanged<String>? onError;
  @override
  State<HelplinePhotoField> createState() => _HelplinePhotoFieldState();
}

class _HelplinePhotoFieldState extends State<HelplinePhotoField> {
  bool _uploading = false;

  Future<void> _pick() async {
    ImageSource? source = ImageSource.gallery;
    if (!kIsWeb) {
      source = await showModalBottomSheet<ImageSource>(
        context: context,
        builder: (c) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(minTileHeight: 56, leading: const Icon(Icons.photo_camera_outlined), title: const Text('Take a photo'), onTap: () => Navigator.pop(c, ImageSource.camera)),
            ListTile(minTileHeight: 56, leading: const Icon(Icons.photo_library_outlined), title: const Text('Choose from gallery'), onTap: () => Navigator.pop(c, ImageSource.gallery)),
          ]),
        ),
      );
      if (source == null) return;
    }
    final XFile? file;
    try {
      file = await ImagePicker().pickImage(source: source, maxWidth: 1024, maxHeight: 1024, imageQuality: 80);
    } catch (_) {
      widget.onError?.call(source == ImageSource.camera ? 'Camera not available — allow camera access or choose from the gallery' : 'Couldn\'t open your photos');
      return;
    }
    if (file == null || !mounted) return;
    final repo = AppScope.read(context);
    setState(() => _uploading = true);
    widget.onBusy?.call(true);
    try {
      final name = await repo.uploadPhoto(await file.readAsBytes());
      widget.onChanged(name);
    } on ApiException catch (e) {
      widget.onError?.call(e.message);
    } catch (_) {
      widget.onError?.call('That photo couldn\'t be uploaded — try another one');
    }
    if (!mounted) return;
    setState(() => _uploading = false);
    widget.onBusy?.call(false);
  }

  @override
  Widget build(BuildContext context) {
    if (_uploading) {
      return const SizedBox(
          height: 48, child: Row(children: [SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5)), SizedBox(width: 12), Text('Uploading photo…', style: FP.small)]));
    }
    if (widget.photo.isNotEmpty) {
      return Row(children: [
        ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(AppScope.read(context).photoUrl(widget.photo), width: 72, height: 72, fit: BoxFit.cover, semanticLabel: 'Your photo')),
        const SizedBox(width: 12),
        OutlinedButton(onPressed: () => widget.onChanged(''), style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48)), child: const Text('Remove')),
      ]);
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton.icon(
        onPressed: _pick,
        style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48), foregroundColor: FP.oliveInk, backgroundColor: FP.warmWhite, side: const BorderSide(color: FP.oliveLine)),
        icon: const Icon(Icons.photo_camera_outlined),
        label: const Text('Add a photo'),
      ),
    );
  }
}

class HelplineError extends StatelessWidget {
  const HelplineError(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: FP.dangerSoft, borderRadius: BorderRadius.circular(12)),
          child: Text(text, style: const TextStyle(color: FP.danger, fontWeight: FontWeight.w700, fontSize: 13.5)),
        ),
      );
}

// ---------------- sighting form ----------------
/// "I spotted a lost pet" ([pet] null) or "Seen" on a missing-pet card. [send] runs the role's reportSighting action.
Future<void> showSightingSheet(BuildContext context, LostPet? pet,
    {required Future<void> Function({String? lostPetId, required String location, required String area, required String note, required String photo}) send}) {
  final location = TextEditingController(), note = TextEditingController();
  var area = '', photo = '', error = '';
  var busy = false, uploading = false;
  return showFpSheet(context, (ctx, set) {
    Future<void> submit() async {
      if (location.text.trim().isEmpty) return set(() => error = 'Tell us where you saw the pet');
      set(() {
        busy = true;
        error = '';
      });
      try {
        await send(lostPetId: pet?.id, location: location.text, area: area, note: note.text, photo: photo);
        if (!ctx.mounted) return;
        Navigator.pop(ctx);
        if (context.mounted) toast(context, 'Thank you! Our team will call the owner 🐾', ms: 3500);
      } on ApiException catch (e) {
        if (ctx.mounted) {
          set(() {
            busy = false;
            error = e.message;
          });
        }
      }
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(pet == null ? 'I spotted a lost pet' : 'Seen ${pet.petName}?', style: FP.display(20)),
      const SizedBox(height: 2),
      Text(pet == null ? 'Tell us where you saw it. Our team checks it against missing-pet reports and calls the owner.' : 'Tell us where — our team will call the owner right away.',
          style: FP.small),
      if (pet != null && pet.photo.isNotEmpty) ...[
        const SizedBox(height: 10),
        ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.network(AppScope.read(ctx).photoUrl(pet.photo), height: 150, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink())),
      ],
      const SizedBox(height: 12),
      TextField(controller: location, maxLength: 200, textInputAction: TextInputAction.next, decoration: const InputDecoration(labelText: 'Where did you see it? *', hintText: 'e.g. Near Gaurav Tower, JLN Marg', counterText: '')),
      const SizedBox(height: 10),
      DropdownButtonFormField<String>(
        initialValue: area,
        decoration: const InputDecoration(labelText: 'Area'),
        items: [const DropdownMenuItem(value: '', child: Text('Not sure')), for (final a in kAreas) DropdownMenuItem(value: a.name, child: Text(a.name))],
        onChanged: (v) => area = v ?? '',
      ),
      const SizedBox(height: 10),
      const Text('Photo (optional)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: FP.inkSoft)),
      const SizedBox(height: 6),
      HelplinePhotoField(
        photo: photo,
        onChanged: (v) => set(() => photo = v),
        onBusy: (b) => set(() => uploading = b),
        onError: (m) => set(() => error = m),
      ),
      const SizedBox(height: 10),
      TextField(controller: note, minLines: 2, maxLines: 4, maxLength: 300, decoration: const InputDecoration(labelText: 'Note (optional)', hintText: 'Which way it went, collar colour, is it hurt…', counterText: '')),
      if (error.isNotEmpty) HelplineError(error),
      const SizedBox(height: 14),
      FilledButton(
        style: helplineButton().copyWith(minimumSize: const WidgetStatePropertyAll(Size.fromHeight(52))),
        onPressed: busy || uploading ? null : submit,
        child: Text(busy ? 'Sending…' : 'Share sighting'),
      ),
    ]);
  });
}
