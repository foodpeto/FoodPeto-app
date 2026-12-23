// Customer-side data: profile, pets, addresses, subscriptions, referral summary, vets.
import 'json.dart';

class Pet {
  const Pet({required this.id, required this.name, required this.species, required this.breed, this.ageY = 0, this.ageM = 0,
      this.weight, this.allergies = const [], this.allergyText = '', this.diet = 'nonveg'});
  final String id, name, species, breed, diet;
  final int ageY, ageM;
  final double? weight;
  /// Menu ingredients found in [allergyText] (allergensFrom), used to flag dishes.
  final List<String> allergies;
  /// What the owner typed in the Allergies field.
  final String allergyText;

  bool get isCat => species == 'cat';
  String get emoji => isCat ? '🐱' : '🐶';

  factory Pet.fromJson(Json j) => Pet(
        id: jStr(j['id']), name: jStr(j['name']), species: jStr(j['species'], 'dog'), breed: jStr(j['breed']),
        ageY: jInt(j['ageY']), ageM: jInt(j['ageM']), weight: j['weight'] is num ? (j['weight'] as num).toDouble() : null,
        allergies: jStrList(j['allergies']), allergyText: jStr(j['allergyText']), diet: jStr(j['diet'], 'nonveg'),
      );

  /// Same fields the web app sends in updateProfile({pets}); the server validates them (cleanPet).
  Json toJson() => {
        'id': id, 'name': name, 'breed': breed, 'species': species, 'diet': diet, 'allergies': allergies, 'allergyText': allergyText,
        'ageY': ageY, 'ageM': ageM, if (weight != null) 'weight': jNum(weight!),
      };
}

class Address {
  const Address({required this.id, required this.label, required this.line, required this.area, required this.km});
  final String id, label, line, area;
  final double km;
  factory Address.fromJson(Json j) =>
      Address(id: jStr(j['id']), label: jStr(j['label'], 'Other'), line: jStr(j['line']), area: jStr(j['area']), km: jDouble(j['km']));
  Json toJson() => {'id': id, 'label': label, 'line': line, 'area': area, 'km': jNum(km)};
}

class Customer {
  const Customer({required this.id, required this.name, required this.phone, required this.email, required this.addresses,
      required this.pets, required this.referralCode, this.joined});
  final String id, name, phone, email, referralCode;
  final List<Address> addresses;
  final List<Pet> pets;
  final int? joined;
  factory Customer.fromJson(Json j) => Customer(
        id: jStr(j['id']), name: jStr(j['name']), phone: jStr(j['phone']), email: jStr(j['email']),
        addresses: jList(j['addresses']).map(Address.fromJson).toList(), pets: jList(j['pets']).map(Pet.fromJson).toList(),
        referralCode: jStr(j['referralCode']), joined: jIntN(j['joined']),
      );
}

class Subscription {
  const Subscription({required this.id, required this.planId, required this.petId, required this.diet, required this.slot, required this.start, required this.status, this.portion});
  final String id, planId, petId, diet, slot, status;
  final String? portion;
  final int start;
  factory Subscription.fromJson(Json j) => Subscription(
      id: jStr(j['id']), planId: jStr(j['planId']), petId: jStr(j['petId']), diet: jStr(j['diet']), slot: jStr(j['slot']),
      start: jInt(j['start']), status: jStr(j['status'], 'active'), portion: jStrN(j['portion']));
}

class ReferralFriend {
  const ReferralFriend({required this.name, required this.joined, required this.qualified});
  final String name;
  final int joined;
  final bool qualified;
  factory ReferralFriend.fromJson(Json j) => ReferralFriend(name: jStr(j['name']), joined: jInt(j['joined']), qualified: j['qualified'] != null && j['qualified'] != false);
}

class Referral {
  const Referral({this.code = '', this.per = 5, this.qualified = 0, this.pending = 0, this.towardNext = 0, this.earned = 0,
      this.used = 0, this.available = 0, this.friends = const []});
  final String code;
  final int per, qualified, pending, towardNext, earned, used, available;
  final List<ReferralFriend> friends;
  factory Referral.fromJson(Json j) => Referral(
        code: jStr(j['code']), per: jInt(j['per'], 5), qualified: jInt(j['qualified']), pending: jInt(j['pending']),
        towardNext: jInt(j['towardNext']), earned: jInt(j['earned']), used: jInt(j['used']), available: jInt(j['available']),
        friends: jList(j['friends']).map(ReferralFriend.fromJson).toList(),
      );
}

class Vet {
  const Vet({required this.id, required this.name, required this.clinic, required this.phone, required this.area, required this.address,
      required this.specialties, required this.modes, required this.consultFee, required this.discountPct, required this.hours});
  final String id, name, clinic, phone, area, address, hours;
  final List<String> specialties, modes;
  final int consultFee;
  final num discountPct;
  factory Vet.fromJson(Json j) => Vet(
        id: jStr(j['id']), name: jStr(j['name']), clinic: jStr(j['clinic']), phone: jStr(j['phone']), area: jStr(j['area']),
        address: jStr(j['address']), specialties: jStrList(j['specialties']), modes: jStrList(j['modes']),
        consultFee: jInt(j['consultFee']), discountPct: j['discountPct'] is num ? j['discountPct'] as num : 0, hours: jStr(j['hours']),
      );
}

/// Groomer or trainer partner (kind: 'groomer' | 'trainer').
class ServicePartner {
  const ServicePartner({required this.id, required this.kind, required this.name, required this.experienceYears, required this.phone, required this.area,
      required this.address, required this.specialties, required this.modes, required this.fee, required this.discountPct, required this.hours});
  final String id, kind, name, phone, area, address, hours;
  final int experienceYears, fee;
  final List<String> specialties, modes;
  final num discountPct;
  factory ServicePartner.fromJson(Json j) => ServicePartner(
        id: jStr(j['id']), kind: jStr(j['kind']), name: jStr(j['name']), experienceYears: jInt(j['experienceYears']), phone: jStr(j['phone']),
        area: jStr(j['area']), address: jStr(j['address']), specialties: jStrList(j['specialties']), modes: jStrList(j['modes']),
        fee: jInt(j['fee']), discountPct: j['discountPct'] is num ? j['discountPct'] as num : 0, hours: jStr(j['hours']),
      );
}

/// Accessories seller as customers see it (name is the shop name).
class AccessorySeller {
  const AccessorySeller({required this.id, required this.name, required this.area, required this.items, required this.fee, this.prices = const {}});
  final String id, name, area;
  final List<String> items; // ticked items + comma-separated "other items"
  final int fee; // lowest price (older sellers: their single average price)
  final Map<String, int> prices; // price per item
  int priceOf(String item) => prices[item] ?? fee;
  factory AccessorySeller.fromJson(Json j) => AccessorySeller(
        id: jStr(j['id']), name: jStr(j['name']), area: jStr(j['area']), fee: jInt(j['fee']),
        prices: jMap(j['prices']).map((k, v) => MapEntry(k, jInt(v))),
        items: [...jStrList(j['specialties']), ...jStr(j['otherItems']).split(',').map((x) => x.trim()).where((x) => x.isNotEmpty)],
      );
}

class ServiceRequest {
  const ServiceRequest({required this.id, required this.kind, required this.partnerName, required this.petName, required this.petSpecies, required this.mode, required this.status, required this.createdAt,
      this.item = '', this.qty = 1, this.price = 0});
  final String id, kind, partnerName, petName, petSpecies, mode, status, item;
  final int createdAt, qty, price; // price: unit price when requested (accessories)
  factory ServiceRequest.fromJson(Json j) => ServiceRequest(
      id: jStr(j['id']), kind: jStr(j['kind']), partnerName: jStr(j['partnerName']), petName: jStr(j['petName']), petSpecies: jStr(j['petSpecies']),
      mode: jStr(j['mode']), status: jStr(j['status'], 'new'), createdAt: jInt(j['createdAt']), item: jStr(j['item']), qty: jInt(j['qty'], 1), price: jInt(j['price']));
}

class VetRequest {
  const VetRequest({required this.id, required this.vetName, required this.petName, required this.petSpecies, required this.mode, required this.status, required this.createdAt});
  final String id, vetName, petName, petSpecies, mode, status;
  final int createdAt;
  factory VetRequest.fromJson(Json j) => VetRequest(
      id: jStr(j['id']), vetName: jStr(j['vetName']), petName: jStr(j['petName']), petSpecies: jStr(j['petSpecies']),
      mode: jStr(j['mode']), status: jStr(j['status'], 'new'), createdAt: jInt(j['createdAt']));
}

/// A missing-pet report (pet helpline). Public fields only — the owner's phone never reaches the apps.
/// [mine] reports carry their [status] (open, found, closed, expired, hidden) and how many riders were [alerted].
class LostPet {
  const LostPet({required this.id, required this.petName, required this.species, required this.description, required this.lastSeen, required this.area,
      required this.lastSeenAt, required this.photo, required this.createdAt, this.sightings = 0, this.mine = false, this.status = 'open', this.alerted = 0, this.near = false});
  final String id, petName, species, description, lastSeen, area, photo, status;
  final int lastSeenAt, createdAt, sightings, alerted;
  final bool mine;
  /// Partner app: the report is in the partner's own area.
  final bool near;
  factory LostPet.fromJson(Json j) => LostPet(
      id: jStr(j['id']), petName: jStr(j['petName']), species: jStr(j['species'], 'dog'), description: jStr(j['description']), lastSeen: jStr(j['lastSeen']),
      area: jStr(j['area']), lastSeenAt: jInt(j['lastSeenAt']), photo: jStr(j['photo']), createdAt: jInt(j['createdAt']), sightings: jInt(j['sightings']),
      mine: jBool(j['mine']), status: jStr(j['status'], 'open'), alerted: jInt(j['alerted']), near: jBool(j['near']));
}
