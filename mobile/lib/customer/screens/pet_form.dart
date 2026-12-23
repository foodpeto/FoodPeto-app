import 'package:flutter/material.dart';

import '../../common/widgets.dart';
import '../../core/logic.dart';
import '../../core/theme.dart';
import '../../models/customer.dart';
import '../../routing/app_scope.dart';
import '../customer_controller.dart';

/// Add / edit pet (PetForm()). In onboarding it is the "Step 2 of 2" page shown until the first pet exists.
class PetFormPage extends StatefulWidget {
  const PetFormPage({super.key, this.pet, this.onboarding = false, this.onDone});
  final Pet? pet;
  final bool onboarding;
  final VoidCallback? onDone;
  @override
  State<PetFormPage> createState() => _PetFormPageState();
}

class _PetFormPageState extends State<PetFormPage> {
  late String _species = widget.pet?.species ?? 'dog';
  late String _diet = widget.pet?.diet ?? 'nonveg';
  late final _name = TextEditingController(text: widget.pet?.name ?? '');
  late final _breed = TextEditingController(text: widget.pet?.breed ?? '');
  late final _ageY = TextEditingController(text: widget.pet == null ? '' : '${widget.pet!.ageY}');
  late final _ageM = TextEditingController(text: widget.pet == null ? '' : '${widget.pet!.ageM}');
  late final _allergy = TextEditingController(text: widget.pet == null ? '' : (widget.pet!.allergyText.isNotEmpty ? widget.pet!.allergyText : widget.pet!.allergies.join(', ')));
  late final _weight = TextEditingController(text: widget.pet?.weight == null ? '' : _fmtNum(widget.pet!.weight!));
  bool _busy = false;

  static String _fmtNum(double v) => v == v.roundToDouble() ? '${v.round()}' : '$v';

  @override
  void dispose() {
    for (final c in [_name, _breed, _ageY, _ageM, _weight, _allergy]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final y = _ageY.text.trim(), m = _ageM.text.trim();
    final age = (int.tryParse(y) ?? 0) * 12 + (int.tryParse(m) ?? 0);
    if (_name.text.trim().isEmpty) return toast(context, "Please enter your pet's name");
    if ((y.isEmpty && m.isEmpty) || age <= 0) return toast(context, "Please enter your pet's age");
    if (_breed.text.trim().isEmpty) return toast(context, "Please enter your pet's breed");
    final repo = AppScope.read(context);
    final allergyText = _allergy.text.trim();
    final me = repo.db.customers.first;
    final id = widget.pet?.id ?? uid('p');
    final w = double.tryParse(_weight.text.trim());
    final p = Pet(
      id: id, name: _name.text.trim(), breed: _breed.text.trim(), species: _species, diet: _diet,
      allergyText: allergyText, allergies: allergensFrom(allergyText, repo.db.recipes),
      ageY: int.tryParse(y) ?? 0, ageM: int.tryParse(m) ?? 0, weight: (w == null || w == 0) ? null : w,
    );
    final pets = me.pets.any((x) => x.id == id) ? me.pets.map((x) => x.id == id ? p : x).toList() : [...me.pets, p];
    setState(() => _busy = true);
    final ok = await runAction(context, () async {
      await AppScope.customer(context).updatePets(pets);
      return true;
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok != true) return;
    CustomerScope.read(context).selectPet(id);
    toast(context, '${p.name} saved 🐾');
    widget.onDone?.call();
  }

  /// Which menu ingredients we read from the allergy text.
  String _allergyHint() {
    final t = _allergy.text.trim();
    if (t.isEmpty) return 'Type anything your pet is allergic to. We flag dishes that contain it.';
    final found = allergensFrom(t, AppScope.read(context).db.recipes);
    return found.isEmpty ? 'None of our menu ingredients found in this text.' : "We'll flag dishes with: ${found.join(', ')}";
  }

  Future<void> _delete() async {
    final me = AppScope.read(context).db.customers.first;
    final ok = await runAction(context, () async {
      await AppScope.customer(context).updatePets(me.pets.where((p) => p.id != widget.pet!.id).toList());
      return true;
    });
    if (ok == true) widget.onDone?.call();
  }

  @override
  Widget build(BuildContext context) {
    Widget label(String t) => Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: FP.inkSoft)));
    final num = const TextInputType.numberWithOptions(decimal: true);
    final form = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.onboarding) ...[
        const Eyebrow('Step 2 of 2'),
        const SizedBox(height: 6),
        Text('Tell us about your pet', style: FP.display(28)),
        const SizedBox(height: 4),
        const Text('We use this to suggest portions and flag allergens on every dish.', style: FP.small),
        const SizedBox(height: 18),
      ] else ...[
        Text('${widget.pet != null ? 'Edit' : 'Add'} pet', style: FP.display(22)),
        const SizedBox(height: 14),
      ],
      label('Pet *'),
      FpSeg(options: const [('dog', '🐶 Dog'), ('cat', '🐱 Cat')], value: _species, onChanged: (v) => setState(() => _species = v)),
      const SizedBox(height: 14),
      TextField(controller: _name, decoration: const InputDecoration(labelText: 'Name of pet *', hintText: 'e.g. Bruno')),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(child: TextField(controller: _ageY, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Age * (years)'))),
        const SizedBox(width: 8),
        Expanded(child: TextField(controller: _ageM, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Months'))),
      ]),
      const SizedBox(height: 14),
      TextField(controller: _weight, keyboardType: num, decoration: const InputDecoration(labelText: 'Weight (kg)')),
      const SizedBox(height: 14),
      TextField(controller: _breed, decoration: const InputDecoration(labelText: 'Breed *', hintText: 'e.g. Labrador, Indie, Persian')),
      const SizedBox(height: 14),
      TextField(
        controller: _allergy,
        maxLength: 300,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(labelText: 'Allergies', hintText: 'e.g. chicken, paneer, sweet potato', counterText: ''),
      ),
      const SizedBox(height: 6),
      Text(_allergyHint(), style: FP.tiny),
      const SizedBox(height: 14),
      label('Food choice *'),
      FpSeg(options: const [('veg', '🥦 Veg'), ('nonveg', '🍗 Non-veg'), ('custom', '🎯 Customised')], value: _diet, onChanged: (v) => setState(() => _diet = v)),
      const SizedBox(height: 18),
      FilledButton(
        onPressed: _busy ? null : _save,
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        child: Text(widget.onboarding ? 'Start ordering 🐾' : 'Save pet'),
      ),
      if (widget.pet != null && !widget.onboarding) ...[
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _busy ? null : _delete,
          style: OutlinedButton.styleFrom(foregroundColor: FP.danger, side: const BorderSide(color: FP.dangerSoft, width: 1.5), backgroundColor: FP.dangerSoft),
          child: const Text('Remove pet'),
        ),
      ],
    ]);
    if (widget.onboarding) {
      return ListView(padding: const EdgeInsets.all(20), children: [form]);
    }
    return form;
  }
}

/// Add/edit pet in a bottom sheet (petSheet()).
Future<void> showPetSheet(BuildContext context, Pet? pet) =>
    showFpSheet(context, (ctx, _) => CustomerScope(controller: CustomerScope.read(context), child: PetFormPage(pet: pet, onDone: () => Navigator.pop(ctx))));
