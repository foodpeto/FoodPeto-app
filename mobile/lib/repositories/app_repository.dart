import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/config.dart';
import '../models/json.dart';
import '../models/snapshot.dart';
import '../services/api_client.dart';
import '../services/live_updates.dart';
import '../services/local_store.dart';

/// The roles the mobile app signs in as. Values match the server's `role` (admin = kitchen staff).
enum AppRole {
  customer('customer'),
  rider('rider'),
  admin('admin');

  const AppRole(this.wire);
  final String wire;
  static AppRole? fromWire(String? s) => AppRole.values.where((r) => r.wire == s).firstOrNull;
}

class LoginResult {
  const LoginResult({this.mustChange = false, this.choose = const []});
  final bool mustChange;
  /// Several accounts matched — the user picks one.
  final List<AppRole> choose;
}

/// Where the latest change came from — like the `src` argument in store.js listeners.
enum ChangeSource { local, remote, auth, online }

/// Holds the signed-in role's snapshot of server data and the auth endpoints.
/// Reads are synchronous from [db]; writes go through [call] (POST /api/rpc) and then re-fetch, exactly as
/// web/shared/store.js does. The server pushes revision changes and every open app re-fetches.
class AppRepository extends ChangeNotifier {
  AppRepository(this.store) {
    api = ApiClient(baseUrl: () => server);
    api.onSessionExpired = () async {
      await _setLogin(null, null);
      try {
        await refresh(source: ChangeSource.auth);
      } catch (_) {}
    };
    live = LiveUpdates(api: api, currentRev: () => db.rev, onChange: () => refresh(source: ChangeSource.remote), onOnline: _setOnline);
  }

  final LocalStore store;
  late final ApiClient api;
  late final LiveUpdates live;

  Snapshot db = Snapshot.empty;
  AppRole? role;
  bool ready = false;
  bool online = true;
  /// Set when the very first load failed (server unreachable) — shows the connection screen.
  String? startupError;
  ChangeSource lastSource = ChangeSource.local;

  String get server => store.server ?? AppConfig.defaultServer;
  Session? get session => db.session;
  bool get signedIn => api.token != null && session != null;
  bool get mustChangePassword => session?.mustChange ?? false;

  Future<void> init() async {
    final (token, r) = await store.readLogin();
    api.token = token;
    role = AppRole.fromWire(r);
    await _firstLoad();
  }

  Future<void> _firstLoad() async {
    try {
      await refresh(source: ChangeSource.auth);
      startupError = null;
      live.start();
    } on ApiException catch (e) {
      startupError = e.message;
      online = false;
    }
    ready = true;
    notifyListeners();
  }

  /// "Save & connect" on the connection screen (old shell: FoodPetoNative.setServer).
  Future<void> setServer(String url) async {
    final u = AppConfig.normalizeServer(url);
    await store.setServer(u.isEmpty || u == AppConfig.defaultServer ? null : u);
    await retry();
  }

  Future<void> retry() async {
    live.stop();
    ready = false;
    notifyListeners();
    await _firstLoad();
  }

  Future<void> _setLogin(String? token, AppRole? r) async {
    api.token = token;
    role = token == null ? null : r;
    await store.writeLogin(token, role?.wire);
  }

  void _setOnline(bool v) {
    if (online == v) return;
    online = v;
    if (v) startupError = null;
    lastSource = ChangeSource.online;
    notifyListeners();
  }

  /// Re-fetches this role's view of the data (GET /api/state).
  Future<void> refresh({ChangeSource source = ChangeSource.local}) async {
    final snap = Snapshot.fromJson(await api.get('/state'));
    if (snap.session == null && api.token != null) await _setLogin(null, null); // expired session
    final serverRole = AppRole.fromWire(snap.session?.role);
    if (serverRole != null && serverRole != role) await _setLogin(api.token, serverRole);
    db = snap;
    online = true;
    lastSource = source;
    notifyListeners();
  }

  /// Runs a server action by name (server/actions.js). Throws [ApiException] with the server's message.
  Future<dynamic> call(String method, [List<Object?> args = const []]) async {
    final r = await api.post('/rpc', {'method': method, 'args': args});
    await refresh();
    return r['result'];
  }

  /// Uploads a JPEG/PNG photo (pet helpline) and returns its file name for use in actions.
  Future<String> uploadPhoto(List<int> bytes) async => jStr((await api.post('/upload', {'data': base64Encode(bytes)}))['photo']);
  /// Public URL of an uploaded photo.
  String photoUrl(String name) => '$server/api/photo/${Uri.encodeComponent(name)}';

  // ---------------- auth (same endpoints and payloads as store.js) ----------------
  /// One login for every account type. Without [role] the server works out which account the email +
  /// password belongs to (pet parent, delivery partner or staff). If it opens more than one, nothing is signed in
  /// and [LoginResult.choose] lists them — call again with the chosen [role].
  Future<LoginResult> login(String email, String password, {AppRole? role}) async {
    final res = await api.post('/auth/login', {if (role != null) 'role': role.wire, 'email': email, 'password': password});
    if (res['choose'] is List) {
      return LoginResult(choose: (res['choose'] as List).map((e) => AppRole.fromWire('$e')).whereType<AppRole>().toList());
    }
    final r = role ?? AppRole.fromWire(res['role'] as String?) ?? AppRole.customer;
    await _setLogin(res['token'] as String, r);
    await refresh(source: ChangeSource.auth);
    return LoginResult(mustChange: res['mustChange'] == true);
  }

  Future<void> signup(AppRole r, Map<String, Object?> fields) async {
    final res = await api.post('/auth/signup', {...fields, 'role': r.wire});
    await _setLogin(res['token'] as String, r);
    await refresh(source: ChangeSource.auth);
  }

  /// Returns the test-mode code when the server runs with EMAIL_MODE=dev.
  Future<String?> forgot(AppRole r, String email) async => (await api.post('/auth/forgot', {'role': r.wire, 'email': email}))['devCode'] as String?;

  Future<void> reset(AppRole r, String email, String code, String password) =>
      api.post('/auth/reset', {'role': r.wire, 'email': email, 'code': code, 'password': password});

  Future<void> changePassword(String current, String next) async {
    await api.post('/auth/password', {'current': current, 'next': next});
    await refresh();
  }

  /// Permanently deletes the signed-in customer / partner account after re-checking email + password.
  Future<void> deleteAccount(String email, String password) async {
    await api.post('/auth/delete', {'email': email, 'password': password});
    await _setLogin(null, null);
    try {
      await refresh(source: ChangeSource.auth);
    } catch (_) {
      db = Snapshot.empty;
      lastSource = ChangeSource.auth;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    try {
      await api.post('/auth/logout');
    } catch (_) {}
    await _setLogin(null, null);
    try {
      await refresh(source: ChangeSource.auth);
    } catch (_) {
      db = Snapshot.empty;
      lastSource = ChangeSource.auth;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    live.stop();
    api.close();
    super.dispose();
  }
}
