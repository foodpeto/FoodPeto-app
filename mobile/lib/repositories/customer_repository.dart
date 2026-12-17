import '../models/customer.dart';
import 'app_repository.dart';

/// One method per customer action in server/actions.js. Arguments are passed exactly as the web
/// customer app sends them; the server validates everything and recomputes prices.
class CustomerRepository {
  const CustomerRepository(this._app);
  final AppRepository _app;

  Future<void> updatePets(List<Pet> pets) => _app.call('updateProfile', [
        {'pets': pets.map((p) => p.toJson()).toList()}
      ]);

  /// Existing addresses are sent back as they are; a new one is sent as {label, area, line} (server assigns id/km).
  Future<void> updateAddresses(List<Map<String, Object?>> addresses) => _app.call('updateProfile', [
        {'addresses': addresses}
      ]);

  /// → {id, total, slot}
  Future<Map<String, dynamic>> placeOrder({required String addressId, required String petId, required String week, required String day,
      required String slot, required String payment, String? coupon, required bool useFreeMeal,
      required List<Map<String, Object?>> items, required Map<String, Object?> instructions}) async {
    final r = await _app.call('placeOrder', [
      {
        'addressId': addressId, 'petId': petId, 'week': week, 'day': day, 'slot': slot, 'payment': payment,
        'coupon': coupon, 'useFreeMeal': useFreeMeal, 'items': items, 'instructions': instructions,
      }
    ]);
    return (r as Map).cast<String, dynamic>();
  }

  Future<void> cancelOrder(String id) => _app.call('cancelOrder', [id]);
  Future<void> rateOrder(String id, int stars, String text) => _app.call('rateOrder', [id, stars, text]);
  Future<void> subscribePlan({required String planId, required String petId, required String diet, required String portion, required String slot}) =>
      _app.call('subscribePlan', [
        {'planId': planId, 'petId': petId, 'diet': diet, 'portion': portion, 'slot': slot}
      ]);
  Future<void> setSubStatus(String id, String status) => _app.call('setSubStatus', [id, status]);
  Future<void> requestVet({required String vetId, required String petId, required String mode, required String message, required String preferred}) =>
      _app.call('requestVet', [
        {'vetId': vetId, 'petId': petId, 'mode': mode, 'message': message, 'preferred': preferred}
      ]);
  Future<void> requestService({required String kind, required String partnerId, required String petId, required String mode, required String message, required String preferred, String? item, int? qty}) =>
      _app.call('requestService', [
        {'kind': kind, 'partnerId': partnerId, 'petId': petId, 'mode': mode, 'message': message, 'preferred': preferred, 'item': ?item, 'qty': ?qty}
      ]);

  // ---------------- pet helpline ----------------
  /// Returns `{id, alerted, area}` — [alerted] is the number of riders on duty in that area right now.
  Future<Map<String, dynamic>> reportLostPet({required String petName, required String species, required String description, required String lastSeen,
          required String area, required int hoursAgo, required String phone, required String photo}) async =>
      ((await _app.call('reportLostPet', [
        {'petName': petName, 'species': species, 'description': description, 'lastSeen': lastSeen, 'area': area, 'hoursAgo': hoursAgo, 'phone': phone, 'photo': photo}
      ])) as Map).cast<String, dynamic>();
  Future<void> closeLostPet(String id, String status) => _app.call('closeLostPet', [id, status]);
  Future<void> reportSighting({String? lostPetId, required String location, required String area, required String note, required String photo}) =>
      _app.call('reportSighting', [{'lostPetId': lostPetId, 'location': location, 'area': area, 'note': note, 'photo': photo}]);
}
