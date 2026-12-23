// Customer app state — the `S` object of web/customer/app.js: cart, selected pet/address, menu filters,
// "Before you order" instructions, free-meal toggle, delivery slot and payment. Cart, pet and address are
// saved on the device under the same keys the web app used ('cart', 'cust.pet', 'cust.addr').
import 'package:flutter/widgets.dart';

import '../core/constants.dart';
import '../core/logic.dart';
import '../models/catalog.dart';
import '../models/customer.dart';
import '../models/json.dart';
import '../models/snapshot.dart';
import '../services/local_store.dart';

class CartLine implements PricedLine {
  CartLine({required this.key, required this.recipeId, required this.name, required this.diet, required this.course, required this.price,
      required this.qty, required this.portion, required this.slot, required this.day});
  final String key, name, diet, portion, slot, day;
  @override
  final String recipeId;
  @override
  final String? course;
  @override
  final int price;
  @override
  int qty;

  factory CartLine.fromJson(Json j) => CartLine(
        key: jStr(j['key']), recipeId: jStr(j['recipeId']), name: jStr(j['name']), diet: jStr(j['diet']), course: jStrN(j['course']),
        price: jInt(j['price']), qty: jInt(j['qty'], 1), portion: jStr(j['portion']), slot: jStr(j['slot']), day: jStr(j['day']),
      );
  Json toJson() => {'key': key, 'recipeId': recipeId, 'name': name, 'diet': diet, 'course': course, 'price': price, 'qty': qty, 'portion': portion, 'slot': slot, 'day': day};
}

class Cart {
  String? week, day, coupon;
  List<CartLine> items = [];
  Json toJson() => {'week': week, 'day': day, 'items': items.map((i) => i.toJson()).toList(), 'coupon': coupon};
  static Cart fromJson(Object? v) {
    final j = jMap(v);
    return Cart()
      ..week = jStrN(j['week'])
      ..day = jStrN(j['day'])
      ..coupon = jStrN(j['coupon'])
      ..items = jList(j['items']).map(CartLine.fromJson).toList();
  }
}

/// "Before you order" notes. `allergies == null` means "not edited yet → start from the pet's allergies".
class InstructionsDraft {
  String comment = '', customText = '', request = '', allergyText = '';
  List<String> customization = [];
  List<String>? allergies;
  Json toJson() => {
        'comment': comment, 'customization': customization, 'customText': customText, 'request': request,
        'allergies': allergies ?? const <String>[], 'allergyText': allergyText,
      };
}

class CustomerController extends ChangeNotifier {
  CustomerController(this._store) {
    cart = _store.getJson('cart', Cart.fromJson) ?? Cart();
    // carts saved before bowls moved to 250 g / 500 g can't be ordered any more
    cart.items.removeWhere((i) => i.course == 'meal' && !kPortions.any((p) => p.id == i.portion));
    petId = _store.getJson<String?>('cust.pet', (v) => v as String?);
    addrId = _store.getJson<String?>('cust.addr', (v) => v as String?);
  }
  final LocalStore _store;

  late Cart cart;
  String? petId, addrId;
  bool vegOnly = false;
  /// 'dog' / 'cat' once the For Cats / For dogs filter is used; null = follow the selected pet.
  String? menuSpecies;
  int weekOffset = 0;
  String day = todayDay();
  bool dayTouched = false;
  String query = '';
  String payment = 'UPI';
  String? deliverySlot;
  InstructionsDraft ins = InstructionsDraft();
  bool useFreeMeal = false;
  bool busy = false;

  void changed() => notifyListeners();

  // ---------- selections ----------
  Pet? pet(Customer? c) => c == null ? null : (c.pets.where((p) => p.id == petId).firstOrNull ?? c.pets.firstOrNull);
  Address? addr(Customer? c) => c == null ? null : (c.addresses.where((a) => a.id == addrId).firstOrNull ?? c.addresses.firstOrNull);

  static String _menuSpeciesOf(Pet? p) => p != null && p.isCat ? 'cat' : 'dog';

  /// Which weekly menu is showing.
  String menuSpeciesFor(Customer? c) => menuSpecies ?? _menuSpeciesOf(pet(c));

  /// For Cats / For dogs: switch menus, and to a pet that eats from that menu so its bowls can be ordered.
  void showMenuFor(Customer? c, String species) {
    final match = c?.pets.where((x) => _menuSpeciesOf(x) == species).firstOrNull;
    if (match != null && _menuSpeciesOf(pet(c)) != species) {
      petId = match.id;
      _store.setJson('cust.pet', match.id);
      ins.allergies = null;
    }
    menuSpecies = species;
    notifyListeners();
  }

  void selectPet(String id) {
    menuSpecies = null;
    petId = id;
    _store.setJson('cust.pet', id);
    ins.allergies = null;
    notifyListeners();
  }

  void selectAddr(String id) {
    addrId = id;
    _store.setJson('cust.addr', id);
    notifyListeners();
  }

  // ---------- cart (web/customer/app.js addLine / bump / clearCart) ----------
  int get cartCount => cart.items.fold(0, (a, i) => a + i.qty);

  int qtyOf(String rid, String slot, String week, String day) => cart.week == week && cart.day == day
      ? cart.items.where((i) => i.recipeId == rid && i.slot == slot).fold(0, (a, i) => a + i.qty)
      : 0;

  void _save() => _store.setJson('cart', cart.toJson());

  void addLine(Recipe r, String portion, String slot, String week, String day, [int qty = 1]) {
    if (cart.items.isEmpty) {
      cart.week = week;
      cart.day = day;
    }
    final key = '${r.id}|$portion|$slot';
    final line = cart.items.where((i) => i.key == key).firstOrNull;
    if (line != null) {
      line.qty += qty;
    } else {
      cart.items.add(CartLine(key: key, recipeId: r.id, name: r.name, diet: r.diet, course: r.course, price: portionPrice(r, portion),
          qty: qty, portion: portion, slot: slot, day: day));
    }
    _save();
    notifyListeners();
  }

  void clearCart() {
    cart = Cart();
    ins = InstructionsDraft();
    useFreeMeal = false;
    deliverySlot = null;
    _save();
    notifyListeners();
  }

  void bump(String rid, String slot, int delta) {
    final lines = cart.items.where((i) => i.recipeId == rid && i.slot == slot).toList();
    if (lines.isEmpty) return;
    final line = lines.last;
    line.qty += delta;
    if (line.qty <= 0) cart.items.remove(line);
    if (cart.items.isEmpty) {
      clearCart();
    } else {
      _save();
      notifyListeners();
    }
  }

  void setCoupon(String? code) {
    cart.coupon = code;
    _save();
    notifyListeners();
  }

  /// Bill preview with the Dart port of logic.js quote() — the server recomputes on placeOrder.
  Quote quoteFor(Snapshot db, {String? coupon, bool freeMeal = false}) =>
      quote(settings: db.settings, recipes: db.recipes, coupons: db.coupons, items: cart.items, couponCode: coupon, freeMeal: freeMeal);

  void resetSession() {
    clearCart();
  }
}

/// Gives customer screens access to [CustomerController] and rebuilds them when it changes.
class CustomerScope extends InheritedNotifier<CustomerController> {
  const CustomerScope({super.key, required CustomerController controller, required super.child}) : super(notifier: controller);
  static CustomerController of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<CustomerScope>()!.notifier!;
  static CustomerController read(BuildContext c) => c.getInheritedWidgetOfExactType<CustomerScope>()!.notifier!;
}

/// Constants used by several customer screens.
final kSlotLabel = {for (final s in kSections) s.id: '${s.emoji} ${s.label}', 'anytime': '🦴 Treat / add-on'};
List<String> get kDeliverySlotList => kDeliverySlots;
