import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Android host features (MainActivity.kt, channel "foodpeto/native") — the same jobs the old
/// WebView shell did: send the user to an update (now the Google Play listing), and vibrate for new delivery requests.
class NativeBridge {
  static const _ch = MethodChannel('foodpeto/native');
  static bool get available => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Opens FoodPeto on Google Play. No APK is downloaded, so no REQUEST_INSTALL_PACKAGES is needed.
  static Future<bool> installUpdate(String url) async {
    if (!available) return false;
    try {
      await _ch.invokeMethod('installUpdate', {'url': url});
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Installed build: {versionCode, versionName, package}, or null off Android.
  static Future<({int code, String name})?> appInfo() async {
    if (!available) return null;
    try {
      final m = await _ch.invokeMapMethod<String, dynamic>('appInfo');
      if (m == null) return null;
      return (code: (m['versionCode'] as num).toInt(), name: '${m['versionName']}');
    } catch (_) {
      return null;
    }
  }

  /// Pattern in milliseconds: vibrate, pause, vibrate… (rider app uses [200, 100, 200]).
  static Future<void> vibrate(List<int> pattern) async {
    if (!available) {
      await HapticFeedback.heavyImpact();
      return;
    }
    try {
      await _ch.invokeMethod('vibrate', {'pattern': pattern});
    } catch (_) {
      await HapticFeedback.heavyImpact();
    }
  }
}
