// Checks the Dart port (lib/core/logic.dart) against outputs of the real web/shared/logic.js.
// Regenerate the fixtures with: node mobile/tool/gen_logic_fixtures.js
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodpeto/core/logic.dart';
import 'package:foodpeto/models/catalog.dart';
import 'package:foodpeto/models/json.dart';

class _Line implements PricedLine {
  _Line(Json j)
      : recipeId = jStr(j['recipeId']),
        course = jStrN(j['course']),
        price = jInt(j['price']),
        qty = jInt(j['qty']);
  @override
  final String recipeId;
  @override
  final String? course;
  @override
  final int price, qty;
}

const _wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
/// JS Date.toDateString(): "Mon Dec 23 2024"
String _toDateString(DateTime d) => '${_wd[d.weekday - 1]} ${_mo[d.month - 1]} ${d.day.toString().padLeft(2, '0')} ${d.year}';

void main() {
  final fx = jsonDecode(File('test/fixtures/logic_fixtures.json').readAsStringSync()) as Map<String, dynamic>;
  final settings = Settings.fromJson(jMap(fx['settings']));
  final coupons = jList(fx['coupons']).map(Coupon.fromJson).toList();
  final recipes = jList(fx['recipes'])
      .map((r) => Recipe(id: r['id'], name: '', ingredients: '', diet: 'veg', price: r['price'], kcal: 0, art: const [], species: const [], tags: const [],
          rating: 0, ratings: 0, available: true, course: r['course']))
      .toList();

  test('quote() matches logic.js', () {
    for (final q in jList(fx['quotes'])) {
      final items = jList(q['items']).map(_Line.new).toList();
      final got = quote(settings: settings, recipes: recipes, coupons: coupons, items: items, couponCode: q['coupon'] as String?, freeMeal: q['freeMeal'] as bool);
      expect(got.toJson(), q['out'], reason: 'items=${q['items']} coupon=${q['coupon']} freeMeal=${q['freeMeal']}');
    }
  });

  test('portionPrice() matches logic.js', () {
    for (final p in jList(fx['portions'])) {
      final r = Recipe.fromJson({'price': p['base'], 'price500': p['price500']});
      expect(portionPrice(r, p['portion'] as String), p['out'], reason: '$p');
    }
  });

  test('ISO weeks match logic.js', () {
    for (final d in jList(fx['dates'])) {
      final date = DateTime(d['y'], d['m'], d['d']);
      final k = weekKey(date);
      expect(k, d['key'], reason: '$d');
      expect(_toDateString(weekStart(k)), d['start'], reason: '$d');
      expect(addWeeks(k, 1), d['next'], reason: '$d');
      expect(addWeeks(k, -1), d['prev'], reason: '$d');
      expect(weekLabel(k), d['label'], reason: '$d');
      expect(_toDateString(dateOf(k, 'wed')), d['wed'], reason: '$d');
    }
  });
}
