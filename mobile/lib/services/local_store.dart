import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Device storage.
/// * Login token + role → secure storage (Keychain / Android Keystore).
/// * Preferences that the web apps keep in localStorage (cart, selected pet/address, server address) → shared_preferences,
///   under the same key names ('foodpeto.cart', 'foodpeto.cust.pet', 'foodpeto.cust.addr').
class LocalStore {
  LocalStore._(this._prefs, this._secure);
  final SharedPreferences? _prefs;
  final FlutterSecureStorage _secure;

  static Future<LocalStore> open() async {
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {/* storage blocked: run without persistence */}
    return LocalStore._(prefs, const FlutterSecureStorage());
  }

  static const _kToken = 'foodpeto.token';
  static const _kRole = 'foodpeto.role';
  static const _kServer = 'foodpeto.server';

  Future<(String?, String?)> readLogin() async {
    try {
      return (await _secure.read(key: _kToken), await _secure.read(key: _kRole));
    } catch (_) {
      return (null, null);
    }
  }

  Future<void> writeLogin(String? token, String? role) async {
    try {
      if (token == null) {
        await _secure.delete(key: _kToken);
        await _secure.delete(key: _kRole);
      } else {
        await _secure.write(key: _kToken, value: token);
        await _secure.write(key: _kRole, value: role);
      }
    } catch (_) {/* keep the in-memory login */}
  }

  String? get server => _prefs?.getString(_kServer);
  Future<void> setServer(String? url) async {
    if (url == null || url.isEmpty) {
      await _prefs?.remove(_kServer);
    } else {
      await _prefs?.setString(_kServer, url);
    }
  }

  T? getJson<T>(String key, T Function(Object? json) parse) {
    final s = _prefs?.getString('foodpeto.$key');
    if (s == null) return null;
    try {
      return parse(jsonDecode(s));
    } catch (_) {
      return null;
    }
  }

  Future<void> setJson(String key, Object? value) async {
    if (value == null) {
      await _prefs?.remove('foodpeto.$key');
    } else {
      await _prefs?.setString('foodpeto.$key', jsonEncode(value));
    }
  }
}
