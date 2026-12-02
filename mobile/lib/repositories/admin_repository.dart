import 'app_repository.dart';

/// One method per staff action used by the mobile admin section (server/actions.js `admin`).
/// Same names and arguments as web/admin/app.js; the server checks the staff role on every call.
class AdminRepository {
  const AdminRepository(this._app);
  final AppRepository _app;

  // ---- live orders ----
  /// New → cooking, cooking → ready. → {status}
  Future<String?> advance(String id) async => ((await _app.call('advance', [id])) as Map?)?['status'] as String?;
  Future<void> setOrderStatus(String id, String status) => _app.call('setOrderStatus', [id, status]);
  Future<void> assignRider(String id, String? riderId) => _app.call('assignRider', [id, riderId]);
  Future<void> setKitchenOpen(bool open) => _app.call('updateSettings', [
        {'kitchenOpen': open}
      ]);

  // ---- delivery partners ----
  Future<void> setRiderOnline(String riderId, bool on) => _app.call('setRiderOnline', [riderId, on]);
  Future<void> setRiderStatus(String riderId, String status, [String reason = '']) => _app.call('setRiderStatus', [riderId, status, reason]);
  /// → {tempPassword, email}
  Future<Map<String, dynamic>> addRider(Map<String, Object?> fields) async => ((await _app.call('addRider', [fields])) as Map).cast<String, dynamic>();
  /// → {tempPassword, email}
  Future<Map<String, dynamic>> resetRiderPassword(String riderId) async =>
      ((await _app.call('resetUserPassword', ['rider', riderId])) as Map).cast<String, dynamic>();

  // ---- weekly menu ----
  /// [publish]: null keeps the current status, true publishes, false saves as draft.
  Future<void> saveMenu(String week, Map<String, Object?> menu, {bool? publish}) =>
      _app.call('saveMenu', [week, menu, ?publish]);
  Future<void> unpublishMenu(String week) => _app.call('unpublishMenu', [week]);
}
