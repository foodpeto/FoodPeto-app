import 'package:flutter/material.dart';

import '../../common/widgets.dart';
import '../../core/constants.dart';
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
  late final Set<String> _allergies = {...?widget.pet?.allergies};
  late final _name = TextEditingController(text: widget.pet?.name ?? '');
  late final _breed = TextEditingController(text: widget.pet?.breed ?? '');
  late final _ageY = TextEditingController(text: widget.pet == null ? '' : '${widget.pet!.ageY}');
  late final _ageM = TextEditingController(text: widget.pet == null ? '' : '${widget.pet!.ageM}');
  late final _weight = TextEditingController(text: widget.pet?.weight == null ? '' : _fmtNum(widget.pet!.weight!));
  bool _busy = false;

  static String _fmtNum(double v) => v == v.roundToDouble() ? '${v.round()}' : '$v';

  @override
  void dispose() {
    for (final c in [_name, _breed, _ageY, _ageM, _weight]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty || _breed.text.trim().isEmpty) return toast(context, 'Please fill the required fields');
    final repo = AppScope.read(context);
    final me = repo.db.customers.first;
    final id = widget.pet?.id ?? uid('p');
    final w = double.tryParse(_weight.text.trim());
    final p = Pet(
      id: id, name: _name.text.trim(), breed: _breed.text.trim(), species: _species, diet: _diet,
      allergies: kAllergens.where(_allergies.contains).toList(),
      ageY: int.tryParse(_ageY.text.trim()) ?? 0, ageM: int.tryParse(_ageM.text.trim()) ?? 0, weight: (w == null || w == 0) ? null : w,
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
        const SizedBox(width: 8),
        SizedBox(width: 100, child: TextField(controller: _weight, keyboardType: num, decoration: const InputDecoration(labelText: 'Weight (kg)'))),
      ]),
      const SizedBox(height: 14),
      TextField(controller: _breed, decoration: const InputDecoration(labelText: 'Breed *', hintText: 'e.g. Labrador, Indie, Persian')),
      const SizedBox(height: 14),
      label('Allergies'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final a in kAllergens)
          FpChip(a, on: _allergies.contains(a), onTap: () => setState(() => _allergies.contains(a) ? _allergies.remove(a) : _allergies.add(a))),
      ]),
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
