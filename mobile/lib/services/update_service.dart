import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/config.dart';
import 'api_client.dart';
import 'native_bridge.dart';

/// A newer version listed in downloads/releases.json (served at GET /api/version → apps[flavor]).
class AppRelease {
  const AppRelease({required this.versionCode, required this.versionName, required this.url, required this.notes,
      required this.minVersionCode, this.sizeMB});
  final int versionCode, minVersionCode;
  final String versionName, url;
  final List<String> notes;
  final num? sizeMB;
}

class UpdateOffer {
  const UpdateOffer(this.release, this.forced, this.installedName);
  final AppRelease release;
  final bool forced;
  final String installedName;
}

/// Same rules as web/shared/update.js for the installed app:
/// newer versionCode → "Update available"; below minVersionCode → "Update required" (can't be dismissed);
/// "Later" hides that version until a newer one appears. Checks on start, every 2 minutes and on resume.
class UpdateService extends ChangeNotifier {
  UpdateService(this._api);
  final ApiClient _api;

  ({int code, String name})? _installed;
  int _dismissedCode = 0;
  UpdateOffer? _offer;
  Timer? _timer;

  UpdateOffer? get offer => _offer;
  String? get installedName => _installed?.name;

  Future<void> start() async {
    _installed = await NativeBridge.appInfo();
    if (_installed == null) return; // web / iOS: no in-app update prompt
    Timer(const Duration(milliseconds: 1500), check);
    _timer = Timer.periodic(const Duration(minutes: 2), (_) => check());
  }

  /// Returns true when an update is being offered.
  Future<bool> check() async {
    final me = _installed;
    if (me == null) return false;
    try {
      final v = await _api.get('/version');
      final rel = (v['apps'] as Map?)?[AppConfig.flavor] as Map?;
      if (rel == null) return false;
      final r = AppRelease(
        versionCode: (rel['versionCode'] as num).toInt(),
        versionName: '${rel['versionName']}',
        url: Uri.parse(_api.uri('/').toString()).resolve('${rel['url']}').toString(),
        notes: ((rel['notes'] as List?) ?? const []).map((e) => '$e').toList(),
        minVersionCode: (rel['minVersionCode'] as num?)?.toInt() ?? 0,
        sizeMB: rel['sizeMB'] as num?,
      );
      if (r.versionCode <= me.code) return false;
      final forced = r.minVersionCode > me.code;
      if (!forced && r.versionCode == _dismissedCode) return false;
      _offer = UpdateOffer(r, forced, me.name);
      notifyListeners();
      return true;
    } catch (_) {
      return false; // offline — try again later
    }
  }

  void later() {
    final o = _offer;
    if (o == null || o.forced) return;
    _dismissedCode = o.release.versionCode;
    _offer = null;
    notifyListeners();
  }

  Future<void> install() async {
    final o = _offer;
    if (o == null) return;
    await NativeBridge.installUpdate(o.release.url);
    if (!o.forced) {
      _offer = null;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
