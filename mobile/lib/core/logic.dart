// Dart translation of web/shared/logic.js (dates/ISO weeks, ids, pricing, bill quote).
// Display-only: the server recomputes every price and total with the original logic.js.
// test/logic_parity_test.dart checks these against outputs of the real logic.js.
import 'dart:math';

import '../models/catalog.dart';
import 'constants.dart';

/// JavaScript Math.round (rounds .5 towards +∞).
int jsRound(num x) => (x + 0.5).floor();

// ---------- dates & ISO weeks ----------
DateTime startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime _addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);
DateTime mondayOf(DateTime d) => _addDays(startOfDay(d), -(d.weekday - 1));

String weekKey([DateTime? date]) {
  final d = date ?? DateTime.now();
  final t = _addDays(startOfDay(d), 3 - (d.weekday - 1));
  final y = t.year;
  final jan4 = DateTime(y, 1, 4);
  final days = t.difference(jan4).inMilliseconds / 864e5;
  final wk = 1 + jsRound((days - 3 + (jan4.weekday - 1)) / 7);
  return '$y-W${wk.toString().padLeft(2, '0')}';
}

bool isWeekKey(Object? k) => k is String && RegExp(r'^\d{4}-W\d{2}$').hasMatch(k);

DateTime weekStart(String key) {
  final parts = key.split('-W');
  final y = int.parse(parts[0]), w = int.parse(parts[1]);
  return _addDays(mondayOf(DateTime(y, 1, 4)), (w - 1) * 7);
}

String addWeeks(String key, int n) => weekKey(_addDays(weekStart(key), 7 * n));
DateTime dateOf(String key, String day) => _addDays(weekStart(key), kDays.indexOf(day));
String todayDay() => kDays[DateTime.now().weekday - 1];

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sept', 'Oct', 'Nov', 'Dec'];
String weekLabel(String key) {
  final s = weekStart(key), e = _addDays(s, 6);
  String f(DateTime d) => '${d.day} ${_months[d.month - 1]}';
  return '${f(s)} – ${f(e)}';
}

// ---------- ids ----------
final _rand = Random();
String _b36(int n) => n.toRadixString(36);
String uid(String p) {
  final t = _b36(DateTime.now().millisecondsSinceEpoch);
  final r = List.generate(4, (_) => _b36(_rand.nextInt(36))).join();
  return p + t.substring(max(0, t.length - 5)) + r;
}

// ---------- pricing ----------
/// price = 250 g bowl (or one pack), price500 = 500 g bowl; dishes without a 500 g price fall back to 1.45×.
int portionPrice(Recipe r, String portion) {
  if (portion != '500 g') return r.price;
  return r.price500 != null && r.price500 != 0 ? r.price500! : jsRound(r.price * 1.45);
}

/// A cart/order line as logic.js sees it.
abstract class PricedLine {
  String get recipeId;
  String? get course;
  int get price;
  int get qty;
}

bool _isMeal(List<Recipe> recipes, PricedLine i) {
  if (i.course != null && i.course!.isNotEmpty) return i.course == 'meal';
  return recipes.where((r) => r.id == i.recipeId).firstOrNull?.course == 'meal';
}

class Quote {
  const Quote({required this.subtotal, required this.delivery, required this.packing, required this.taxes,
      required this.discount, required this.freeMeal, required this.total, this.coupon, this.couponError});
  final int subtotal, delivery, packing, taxes, discount, freeMeal, total;
  final String? coupon, couponError;

  Map<String, Object?> toJson() => {
        'subtotal': subtotal, 'delivery': delivery, 'packing': packing, 'taxes': taxes, 'discount': discount,
        'freeMeal': freeMeal, 'total': total, 'coupon': coupon, 'couponError': couponError,
      };
}

/// Bill for a cart. [freeMeal] → one meal bowl free (the priciest one, up to settings.freeMealCap).
Quote quote({required Settings settings, required List<Recipe> recipes, required List<Coupon> coupons,
    required List<PricedLine> items, String? couponCode, bool freeMeal = false}) {
  final s = settings;
  final subtotal = items.fold<int>(0, (a, i) => a + i.price * i.qty);
  final delivery = subtotal >= s.freeAbove || subtotal == 0 ? 0 : s.deliveryFee;
  final packing = subtotal != 0 ? s.packing : 0;
  var free = 0;
  if (freeMeal) {
    final meals = items.where((i) => _isMeal(recipes, i)).toList();
    if (meals.isNotEmpty) free = min(meals.map((i) => i.price).reduce(max), s.freeMealCap == 0 ? 300 : s.freeMealCap);
  }
  var discount = 0;
  String? couponError;
  Coupon? coupon;
  if (couponCode != null && couponCode.isNotEmpty) {
    coupon = coupons.where((c) => c.code == couponCode.toUpperCase() && c.active).firstOrNull;
    if (coupon == null) {
      couponError = 'Invalid or expired code';
    } else if (subtotal < coupon.min) {
      couponError = 'Add ₹${coupon.min - subtotal} more to use ${coupon.code}';
      coupon = null;
    } else if (coupon.type == 'pct') {
      discount = min(jsRound(((subtotal - free) * coupon.value) / 100), coupon.max);
    } else if (coupon.type == 'flat') {
      discount = min(coupon.value, subtotal - free);
    } else if (coupon.type == 'delivery') {
      discount = delivery;
    }
  }
  final taxable = max(0, subtotal - free - (coupon != null && coupon.type != 'delivery' ? discount : 0));
  final taxes = jsRound((taxable * s.gstPct) / 100);
  final total = max(0, subtotal + delivery + packing + taxes - discount - free);
  return Quote(subtotal: subtotal, delivery: delivery, packing: packing, taxes: taxes, discount: discount,
      freeMeal: free, total: total, coupon: coupon?.code, couponError: couponError);
}


// ---------- allergies: free text → menu ingredients (allergensFrom in logic.js) ----------
const _ingDrop = {'scrambled', 'rolled', 'slow', 'cooked', 'simmered', 'ocean', 'wild', 'white', 'brown', 'fresh', 'boiled'};
const _ingNotAlone = {'sweet', 'green', 'oil', 'broth', 'flour', 'free', 'honey', 'nutritional', 'calcium', 'and', 'with'};

String _stemWord(String w) {
  if (w.length > 4 && w.endsWith('oes')) return w.substring(0, w.length - 2);
  if (w.length > 4 && w.endsWith('ies')) return '${w.substring(0, w.length - 3)}y';
  if (w.length > 3 && w.endsWith('s') && !w.endsWith('ss')) return w.substring(0, w.length - 1);
  return w;
}

List<String> _rawWords(String s) => s.toLowerCase().split(RegExp(r'[^a-z0-9]+')).where((w) => w.isNotEmpty).toList();
List<String> _ingWords(String s) => _rawWords(s).map(_stemWord).toList();

bool _hasSeq(List<String> hay, List<String> seq) {
  if (seq.isEmpty) return false;
  for (var i = 0; i + seq.length <= hay.length; i++) {
    var ok = true;
    for (var j = 0; j < seq.length && ok; j++) {
      ok = hay[i + j] == seq[j];
    }
    if (ok) return true;
  }
  return false;
}

/// True when [term] appears in [text] as whole words, plurals ignored.
bool mentions(String text, String term) => _hasSeq(_ingWords(text), _ingWords(term));

/// Does a dish contain this saved allergy? Category names (Dairy, Fish…) use kAllergenRx.
bool dishHasAllergen(Recipe r, String allergy) {
  final text = '${r.ingredients} ${r.name}';
  final rx = kAllergenRx[allergy];
  return rx != null ? rx.hasMatch(text) : mentions(text, allergy);
}

/// Menu ingredients found in the owner's allergy text, spelled as on the menu.
List<String> allergensFrom(String text, List<Recipe> recipes) {
  final said = _ingWords(text);
  if (said.isEmpty) return const [];
  final phrases = <List<String>>[];
  final singles = <String, String>{};
  for (final r in recipes) {
    for (final ing in r.ingredients.split(',')) {
      final raw = _rawWords(ing).where((w) => !_ingDrop.contains(w)).toList();
      if (raw.isEmpty) continue;
      if (raw.length > 1) phrases.add(raw);
      for (final w in raw) {
        final s = _stemWord(w);
        if (s.length >= 3 && !RegExp(r'^\d+$').hasMatch(s) && !_ingNotAlone.contains(s)) singles.putIfAbsent(s, () => w);
      }
    }
  }
  String cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
  final out = <String>[];
  final covered = <String>{};
  void add(String label, Iterable<String> stems) {
    if (!out.any((x) => x.toLowerCase() == label.toLowerCase())) out.add(label);
    covered.addAll(stems);
  }

  phrases.sort((a, b) => b.length - a.length);
  for (final p in phrases) {
    final st = p.map(_stemWord).toList();
    if (_hasSeq(said, st)) add(cap(p.join(' ')), st);
  }
  for (final s in said) {
    if (singles.containsKey(s) && !covered.contains(s)) add(cap(singles[s]!), [s]);
  }
  final rest = said.where((w) => !covered.contains(w)).toList();
  final restText = rest.join(' ');
  for (final a in kAllergens) {
    final s = _stemWord(a.toLowerCase());
    if ((rest.contains(s) || kAllergenRx[a]!.hasMatch(restText)) && recipes.any((r) => dishHasAllergen(r, a))) add(a, [s]);
  }
  return out;
}
