// Customer-side display rules translated from web/customer/app.js (what to show / suggest).
// The server re-checks species, diet, menu and availability when an order is placed.
import '../core/constants.dart';
import '../core/logic.dart';
import '../models/catalog.dart';
import '../models/customer.dart';
import '../models/snapshot.dart';

/// 'past' | 'today' | 'future' for a day of a week.
String dayState(String week, String day) {
  final d = dateOf(week, day);
  final t = startOfDay(DateTime.now());
  return d.isBefore(t) ? 'past' : d == t ? 'today' : 'future';
}

/// Only food made for the selected pet: right species, and no non-veg for veg pets.
bool fitsPet(Recipe r, Pet? p) => p == null || (r.species.contains(p.species) && !(p.diet == 'veg' && r.diet == 'nonveg'));

String petKind(Pet? p) => p == null ? 'pet' : (p.isCat ? 'cat' : 'dog');

String whyNot(Recipe r, Pet p) =>
    !r.species.contains(p.species) ? 'made for ${r.species.join(' & ')}s only' : "it's non-veg and ${p.name} eats veg";

String recommendedPortion(Pet? p) {
  if (p == null) return 'Regular';
  final w = p.weight;
  // JS: p.weight < 10 ? Small : p.weight <= 25 ? Regular : Large (undefined weight → comparisons false → Large)
  if (w == null) return 'Large';
  return w < 10 ? 'Small' : w <= 25 ? 'Regular' : 'Large';
}

/// First allergen of the pet found in the dish (ALLERGEN_RX), or null.
String? allergyHit(Recipe r, Pet? p) {
  if (p == null || p.allergies.isEmpty) return null;
  final text = '${r.ingredients} ${r.name}';
  for (final a in p.allergies) {
    final rx = kAllergenRx[a] ?? RegExp(a.replaceAll(RegExp(r'[^\w ]'), ''), caseSensitive: false);
    if (rx.hasMatch(text)) return a;
  }
  return null;
}

/// Published dishes for a day & slot that are available and suit the pet (non-veg first, then veg).
List<Recipe> dishesFor(Snapshot db, String week, String day, String slot, Pet? p) {
  final m = db.publishedMenu(week);
  if (m == null) return const [];
  final s = m.days[day]?[slot];
  if (s == null) return const [];
  return [s.nonveg, s.veg].whereType<String>().map(db.recipe).whereType<Recipe>().where((r) => r.available && fitsPet(r, p)).toList();
}

bool onMenu(Snapshot db, String week, String day, String id) {
  final m = db.publishedMenu(week);
  return m != null && kSlots.any((s) => m.slot(day, s).has(id));
}

/// Recipes in a category — only ones suitable for the selected pet (catList()).
List<Recipe> catList(Snapshot db, String? cat, Pet? p) {
  var list = db.recipes.where((r) => r.available && fitsPet(r, p));
  bool rx(String pattern, String s) => RegExp(pattern, caseSensitive: false).hasMatch(s);
  switch (cat) {
    case 'dog' || 'cat':
      list = list.where((r) => r.course == 'meal');
    case 'puppy':
      list = list.where((r) => r.course == 'meal' && (r.tags.contains('Puppy') || rx('egg|curd|khichdi', r.name)));
    case 'kitten':
      list = list.where((r) => r.course == 'meal' && (r.tags.contains('Kitten') || rx('pâté|tuna|fish', r.name)));
    case 'veg':
      list = list.where((r) => r.diet != 'nonveg' && r.course == 'meal');
    case 'treat':
      list = list.where((r) => r.course == 'treat');
    case 'addon':
      list = list.where((r) => r.course == 'addon');
    case 'gentle':
      list = list.where((r) => rx('khichdi|congee|curd|pâté|rice', r.name));
    case 'best':
      list = list.where((r) => r.rating >= 4.6 || r.tags.contains('Bestseller'));
  }
  return list.toList();
}

const kCategoryTitles = {
  'dog': 'Dog meals', 'cat': 'Cat meals', 'puppy': 'For puppies', 'kitten': 'For kittens', 'veg': 'Veg & egg bowls',
  'treat': 'Treats', 'addon': 'Add-ons', 'gentle': 'Gentle on tummies', 'best': 'Bestsellers',
};

/// Home-screen category tiles for the pet type, hiding empty ones.
List<(String id, String emoji, String label)> homeCategories(Snapshot db, Pet? p) {
  final isCat = petKind(p) == 'cat';
  final base = isCat
      ? [('cat', '🐱', 'Cat meals'), ('kitten', '🐈', 'Kitten')]
      : [('dog', '🐶', 'Dog meals'), ('puppy', '🐕', 'Puppy'), ('veg', '🥦', 'Veg bowls')];
  return [
    ...base,
    ('treat', isCat ? '🐟' : '🦴', 'Treats'), ('addon', '🥣', 'Add-ons'), ('gentle', '🌿', 'Gentle tummy'), ('best', '⭐', 'Bestsellers'),
  ].where((c) => catList(db, c.$1, p).isNotEmpty).toList();
}
