import 'app_repository.dart';

/// One method per delivery-partner action in server/actions.js.
class RiderRepository {
  const RiderRepository(this._app);
  final AppRepository _app;

  Future<void> setOnline(bool on) => _app.call('setOnline', [on]);
  Future<void> acceptOrder(String id) => _app.call('acceptOrder', [id]);
  Future<void> declineOrder(String id) => _app.call('declineOrder', [id]);
  Future<void> markArrived(String id) => _app.call('markArrived', [id]);
  Future<void> pickUp(String id) => _app.call('pickUp', [id]);

  /// → {ok, pay}
  Future<Map<String, dynamic>> deliver(String id, String otp) async => ((await _app.call('deliver', [id, otp])) as Map).cast<String, dynamic>();
  Future<void> reportSighting({String? lostPetId, required String location, required String area, required String note, required String photo}) =>
      _app.call('reportSighting', [{'lostPetId': lostPetId, 'location': location, 'area': area, 'note': note, 'photo': photo}]);
}
