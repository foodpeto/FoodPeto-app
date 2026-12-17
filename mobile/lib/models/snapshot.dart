// The role-filtered snapshot returned by GET /api/state (server/api.js snapshot()).
import 'catalog.dart';
import 'customer.dart';
import 'json.dart';
import 'order.dart';

class Session {
  const Session({required this.role, required this.email, required this.mustChange, this.customerId, this.riderId,
      this.staffId, this.staffRole, this.staffName});
  final String role, email;
  final bool mustChange;
  final String? customerId, riderId;
  /// Staff only: owner / manager / kitchen.
  final String? staffId, staffRole, staffName;
  factory Session.fromJson(Json j) => Session(
      role: jStr(j['role']), email: jStr(j['email']), mustChange: jBool(j['mustChange']),
      customerId: jStrN(j['customerId']), riderId: jStrN(j['riderId']),
      staffId: jStrN(j['staffId']), staffRole: jStrN(j['staffRole']), staffName: jStrN(j['staffName']));
}

/// Delivery partner as the partner sees themself (full record) or as a customer sees them (name, rating, vehicle, phone).
class Rider {
  const Rider({required this.id, required this.name, required this.rating, required this.vehicle, required this.phone,
      this.email = '', this.status = 'approved', this.online = false, this.joined = '', this.licence, this.appliedAt, this.statusReason,
      this.area, this.hasLogin = false});
  final String id, name, vehicle, phone, email, status, joined;
  /// Staff view only: preferred area and whether the partner has a login.
  final String? area;
  final bool hasLogin;
  final double rating;
  final bool online;
  final String? licence, statusReason;
  final int? appliedAt;
  bool get approved => status == 'approved';
  factory Rider.fromJson(Json j) => Rider(
        id: jStr(j['id']), name: jStr(j['name']), rating: jDouble(j['rating'], 5), vehicle: jStr(j['vehicle']), phone: jStr(j['phone']),
        email: jStr(j['email']), status: jStr(j['status'], 'approved'), online: jBool(j['online']), joined: jStr(j['joined']),
        licence: jStrN(j['licence']), appliedAt: jIntN(j['appliedAt']), statusReason: jStrN(j['statusReason']),
        area: jStrN(j['area']), hasLogin: jBool(j['hasLogin']),
      );
}

class Snapshot {
  const Snapshot({this.rev = -1, this.settings = const Settings(), this.recipes = const [], this.menus = const {}, this.banners = const [],
      this.plans = const [], this.coupons = const [], this.customers = const [], this.riders = const [], this.orders = const [],
      this.subscriptions = const [], this.vets = const [], this.vetRequests = const [], this.groomers = const [], this.trainers = const [], this.accessories = const [], this.serviceRequests = const [], this.lostPets = const [], this.referral = const Referral(), this.session});
  final int rev;
  final Settings settings;
  final List<Recipe> recipes;
  final Map<String, Menu> menus;
  final List<PromoBanner> banners;
  final List<Plan> plans;
  final List<Coupon> coupons;
  final List<Customer> customers;
  final List<Rider> riders;
  final List<Order> orders;
  final List<Subscription> subscriptions;
  final List<Vet> vets;
  final List<VetRequest> vetRequests;
  final List<ServicePartner> groomers, trainers;
  final List<AccessorySeller> accessories;
  final List<ServiceRequest> serviceRequests;
  final List<LostPet> lostPets;
  final Referral referral;
  final Session? session;

  static const empty = Snapshot();

  Recipe? recipe(String id) => recipes.where((r) => r.id == id).firstOrNull;
  Rider? rider(String id) => riders.where((r) => r.id == id).firstOrNull;
  Order? order(String id) => orders.where((o) => o.id == id).firstOrNull;
  Plan? plan(String id) => plans.where((p) => p.id == id).firstOrNull;
  Customer? customer(String id) => customers.where((c) => c.id == id).firstOrNull;
  Menu? publishedMenu(String week) { final m = menus[week]; return m != null && m.published ? m : null; }

  factory Snapshot.fromJson(Json j) => Snapshot(
        rev: jInt(j['rev'], -1), settings: Settings.fromJson(jMap(j['settings'])),
        recipes: jList(j['recipes']).map(Recipe.fromJson).toList(),
        menus: jMap(j['menus']).map((k, v) => MapEntry(k, Menu.fromJson(jMap(v)))),
        banners: jList(j['banners']).map(PromoBanner.fromJson).toList(), plans: jList(j['plans']).map(Plan.fromJson).toList(),
        coupons: jList(j['coupons']).map(Coupon.fromJson).toList(), customers: jList(j['customers']).map(Customer.fromJson).toList(),
        riders: jList(j['riders']).map(Rider.fromJson).toList(), orders: jList(j['orders']).map(Order.fromJson).toList(),
        subscriptions: jList(j['subscriptions']).map(Subscription.fromJson).toList(), vets: jList(j['vets']).map(Vet.fromJson).toList(),
        vetRequests: jList(j['vetRequests']).map(VetRequest.fromJson).toList(),
        groomers: jList(j['groomers']).map(ServicePartner.fromJson).toList(), trainers: jList(j['trainers']).map(ServicePartner.fromJson).toList(),
        accessories: jList(j['accessories']).map(AccessorySeller.fromJson).toList(),
        serviceRequests: jList(j['serviceRequests']).map(ServiceRequest.fromJson).toList(), lostPets: jList(j['lostPets']).map(LostPet.fromJson).toList(), referral: Referral.fromJson(jMap(j['referral'])),
        session: j['session'] is Map ? Session.fromJson(jMap(j['session'])) : null,
      );
}
