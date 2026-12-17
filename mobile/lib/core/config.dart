import 'package:flutter/foundation.dart';

/// Build-time settings.
///
/// * `API_BASE`  – the FoodPeto server baked into the build, e.g.
///  `flutter build apk --dart-define=API_BASE=http://192.168.31.90:5173` (tools/build-apk.js passes android/build.json → server).
///   Users can still change it on the "Can't reach FoodPeto" screen, like the old app.
/// * `APP_FLAVOR` – which release channel in downloads/releases.json this build updates from (default `customer`,
///   the package this app replaces).
class AppConfig {
  static const _apiBase = String.fromEnvironment('API_BASE');
  static const flavor = String.fromEnvironment('APP_FLAVOR', defaultValue: 'customer');

  /// The default server when the user hasn't set one.
  static String get defaultServer {
    if (_apiBase.isNotEmpty) return normalizeServer(_apiBase);
    if (kIsWeb) {
      // `flutter run -d web-server --web-port 5180` serves only the Flutter bundle, so talk to the
      // FoodPeto backend on 5173 on the same host. Builds served next to /api keep using their own origin.
      final base = Uri.base;
      if (base.port == 5180) return base.replace(port: 5173).origin;
      return base.origin;
    }
    // Live FoodPeto server, so a plain `flutter build apk` also works on real phones.
    // For the Android emulator against a PC server: --dart-define=API_BASE=http://10.0.2.2:5173
    return productionServer;
  }

  /// The live backend (EC2). Change this when the server moves (e.g. to an https:// domain).
  static const productionServer = 'http://107.20.152.205';

  /// Public "Account deletion terms" page, linked from the delete account sheet.
  static const accountDeletionUrl = '$productionServer/delete-account/';

  /// Legal pages on the public website, linked from the sign-up form.
  static const termsUrl = 'https://foodpeto.com/terms-of-service/';
  static const privacyUrl = 'https://foodpeto.com/privacy-policy/';

  /// Same normalisation as the old shell's setServer(): trim, add http://, drop trailing slashes.
  static String normalizeServer(String url) {
    var u = url.trim();
    if (u.isEmpty) return u;
    if (!u.startsWith('http://') && !u.startsWith('https://')) u = 'http://$u';
    return u.replaceAll(RegExp(r'/+$'), '');
  }
}
