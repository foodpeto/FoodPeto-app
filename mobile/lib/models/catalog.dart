// Kitchen catalogue data from GET /api/state: settings, recipes, weekly menus, banners, plans, coupons.
import 'json.dart';

class Settings {
  const Settings({this.city = 'Jaipur', this.deliveryFee = 0, this.freeAbove = 0, this.packing = 0, this.gstPct = 0,
      this.kitchenOpen = true, this.phone = '', this.kitchen = '', this.cutoff = '', this.referralsPerReward = 5, this.freeMealCap = 300, this.rescueContacts = const []});
  final String city, phone, kitchen, cutoff;
  final int deliveryFee, freeAbove, packing, referralsPerReward, freeMealCap;
  final num gstPct;
  final bool kitchenOpen;
  /// Pet helpline: rescue groups shown on the helpline screen (editable in the admin console).
  final List<RescueContact> rescueContacts;

  factory Settings.fromJson(Json j) => Settings(
        city: jStr(j['city'], 'Jaipur'), deliveryFee: jInt(j['deliveryFee']), freeAbove: jInt(j['freeAbove']),
        packing: jInt(j['packing']), gstPct: j['gstPct'] is num ? j['gstPct'] as num : 0, kitchenOpen: jBool(j['kitchenOpen']),
        phone: jStr(j['phone']), kitchen: jStr(j['kitchen']), cutoff: jStr(j['cutoff']),
        referralsPerReward: jInt(j['referralsPerReward'], 5), freeMealCap: jInt(j['freeMealCap']),
        rescueContacts: jList(j['rescueContacts']).map(RescueContact.fromJson).toList(),
      );
}

class RescueContact {
  const RescueContact({required this.name, required this.phone, this.whatsapp = false});
  final String name, phone;
  /// Takes WhatsApp calls only — open the chat instead of dialling.
  final bool whatsapp;
  factory RescueContact.fromJson(Json j) => RescueContact(name: jStr(j['name']), phone: jStr(j['phone']), whatsapp: jBool(j['whatsapp']));
}

class Recipe {
  const Recipe({required this.id, required this.name, required this.ingredients, required this.diet, required this.price,
      required this.kcal, required this.art, required this.species, required this.tags, required this.rating,
      required this.ratings, required this.available, required this.course, this.price500});
  final String id, name, ingredients, diet, course;
  final int price, kcal, ratings;
  /// Price of the 500 g bowl (price is the 250 g bowl).
  final int? price500;
  final List<String> art, species, tags;
  final double rating;
  final bool available;

  factory Recipe.fromJson(Json j) => Recipe(
        id: jStr(j['id']), name: jStr(j['name']), ingredients: jStr(j['ingredients']), diet: jStr(j['diet'], 'veg'),
        price: jInt(j['price']), kcal: jInt(j['kcal']), art: jStrList(j['art']), species: jStrList(j['species']),
        tags: jStrList(j['tags']), rating: jDouble(j['rating']), ratings: jInt(j['ratings']), available: jBool(j['available']),
        course: jStr(j['course'], 'meal'), price500: jIntN(j['price500']),
      );
}

class Menu {
  const Menu({required this.status, required this.days, this.note = '', this.publishedAt, this.catDays, this.catNote = ''});
  final String status, note;
  final int? publishedAt;
  /// day → section (nonveg / egg / veg) → recipe id. This is the dog menu.
  final Map<String, Map<String, String?>> days;
  /// The cat menu (menu.cats on the server): day → section (nonveg / egg) → recipe id. Null on weeks without one.
  final Map<String, Map<String, String?>>? catDays;
  final String catNote;

  bool get published => status == 'published';
  bool get hasCatMenu => catDays != null;
  Map<String, Map<String, String?>>? daysFor(String species) => species == 'cat' ? catDays : days;
  String noteFor(String species) => species == 'cat' ? catNote : note;
  String? dish(String day, String section, [String species = 'dog']) => daysFor(species)?[day]?[section];
  /// On either the dog or the cat menu that day.
  bool has(String day, String id) => (days[day]?.containsValue(id) ?? false) || (catDays?[day]?.containsValue(id) ?? false);

  static Map<String, Map<String, String?>> _grid(Object? v) => jMap(v).map((d, v) => MapEntry(d, jMap(v).map((s, x) => MapEntry(s, x is String ? x : null))));

  factory Menu.fromJson(Json j) {
    final cats = j['cats'] is Map ? jMap(j['cats']) : null;
    return Menu(
      status: jStr(j['status'], 'draft'), note: jStr(j['note']), publishedAt: jIntN(j['publishedAt']),
      days: _grid(j['days']),
      catDays: cats == null ? null : _grid(cats['days']), catNote: cats == null ? '' : jStr(cats['note']),
    );
  }
}

class PromoBanner {
  const PromoBanner({required this.id, required this.title, required this.sub, required this.cta, required this.tone, required this.emoji});
  final String id, title, sub, cta, tone, emoji;
  factory PromoBanner.fromJson(Json j) => PromoBanner(
      id: jStr(j['id']), title: jStr(j['title']), sub: jStr(j['sub']), cta: jStr(j['cta']), tone: jStr(j['tone'], 'pine'), emoji: jStr(j['emoji']));
}

class Plan {
  const Plan({required this.id, required this.name, required this.days, required this.mealsPerDay, required this.price,
      required this.mrp, required this.badge, required this.desc, required this.active, this.prices});
  final String id, name, badge, desc;
  final int days, mealsPerDay, price, mrp;
  final bool active;
  /// section → bowl size → price; null for older plans with one flat price.
  final Map<String, Map<String, int>>? prices;
  int priceFor(String diet, String portion) => prices?[diet]?[portion] ?? price;
  factory Plan.fromJson(Json j) => Plan(
        id: jStr(j['id']), name: jStr(j['name']), days: jInt(j['days'], 1), mealsPerDay: jInt(j['mealsPerDay'], 1),
        price: jInt(j['price']), mrp: jInt(j['mrp']), badge: jStr(j['badge']), desc: jStr(j['desc']), active: jBool(j['active'], true),
        prices: j['prices'] is Map ? jMap(j['prices']).map((d, v) => MapEntry(d, jMap(v).map((s, x) => MapEntry(s, jInt(x))))) : null,
      );
}

class Coupon {
  const Coupon({required this.code, required this.desc, required this.type, required this.value, required this.max, required this.min, required this.active});
  final String code, desc, type;
  final int value, max, min;
  final bool active;
  factory Coupon.fromJson(Json j) => Coupon(
        code: jStr(j['code']), desc: jStr(j['desc']), type: jStr(j['type']), value: jInt(j['value']), max: jInt(j['max']),
        min: jInt(j['min']), active: jBool(j['active'], true),
      );
}
