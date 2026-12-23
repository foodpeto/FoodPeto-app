// Customer-side display rules translated from web/customer/app.js (what to show / suggest).
// The server re-checks species, diet, menu and availability when an order is placed.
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

/// Only food made for the selected pet: right species, and only veg for veg pets (egg bowls have their own section).
bool fitsPet(Recipe r, Pet? p) => p == null || (r.species.contains(p.species) && !(p.diet == 'veg' && r.diet != 'veg'));

String petKind(Pet? p) => p == null ? 'pet' : (p.isCat ? 'cat' : 'dog');
/// The weekly menu a pet eats from: 'cat' or 'dog'.
String menuSpeciesOf(Pet? p) => p != null && p.isCat ? 'cat' : 'dog';

String whyNot(Recipe r, Pet p) =>
    !r.species.contains(p.species) ? 'made for ${r.species.join(' & ')}s only' : "it isn't veg and ${p.name} eats veg";

String recommendedPortion(Pet? p) {
  final w = p?.weight;
  return w != null && w < 10 ? '250 g' : '500 g';
}

/// First allergen of the pet found in the dish (ALLERGEN_RX), or null.
String? allergyHit(Recipe r, Pet? p) {
  if (p == null || p.allergies.isEmpty) return null;
  for (final a in p.allergies) {
    if (dishHasAllergen(r, a)) return a;
  }
  return null;
}

/// The available dish in a menu section (non-veg / egg / veg) on a day, or null.
/// species picks the dog menu ('dog') or the cat menu ('cat').
Recipe? dishOf(Snapshot db, String week, String day, String section, [String species = 'dog']) {
  final id = db.publishedMenu(week)?.dish(day, section, species);
  final r = id == null ? null : db.recipe(id);
  return r != null && r.available ? r : null;
}

bool onMenu(Snapshot db, String week, String day, String id) => db.publishedMenu(week)?.has(day, id) ?? false;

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
      list = list.where((r) => r.course == 'meal' && (r.tags.contains('Kitten') || rx('pâté|tuna|fish|sardine', r.name)));
    case 'veg' || 'egg':
      list = list.where((r) => r.diet == cat && r.course == 'meal');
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
  'dog': 'Dog meals', 'cat': 'Cat meals', 'puppy': 'For puppies', 'kitten': 'For kittens', 'egg': 'Egg meals', 'veg': 'Veg bowls',
  'treat': 'Treats', 'addon': 'Add-ons', 'gentle': 'Gentle on tummies', 'best': 'Bestsellers',
};

/// Home-screen category tiles for the pet type, hiding empty ones.
List<(String id, String emoji, String label)> homeCategories(Snapshot db, Pet? p) {
  final isCat = petKind(p) == 'cat';
  final base = isCat
      ? [('cat', '🐱', 'Cat meals'), ('kitten', '🐈', 'Kitten')]
      : [('dog', '🐶', 'Dog meals'), ('puppy', '🐕', 'Puppy')];
  return [
    ...base, ('egg', '🥚', 'Egg meals'), ('veg', '🥦', 'Veg bowls'),
    ('treat', isCat ? '🐟' : '🦴', 'Treats'), ('addon', '🥣', 'Add-ons'), ('gentle', '🌿', 'Gentle tummy'), ('best', '⭐', 'Bestsellers'),
  ].where((c) => catList(db, c.$1, p).isNotEmpty).toList();
}
