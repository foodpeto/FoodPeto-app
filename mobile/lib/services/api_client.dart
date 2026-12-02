import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Error with the server's friendly message (server/api.js sends `{error}`).
class ApiException implements Exception {
  ApiException(this.message, [this.status]);
  final String message;
  final int? status;
  bool get unreachable => status == null;
  @override
  String toString() => message;
}

/// Thin HTTP client for the existing FoodPeto API. Same request/response format as web/shared/store.js.
class ApiClient {
  ApiClient({required String Function() baseUrl, http.Client? client})
      : _base = baseUrl,
        _client = client ?? http.Client();

  final String Function() _base;
  final http.Client _client;
  String? token;

  /// Called when the server rejects the token (expired / revoked session).
  void Function()? onSessionExpired;

  Uri uri(String path) => Uri.parse('${_base()}/api$path');

  Future<Map<String, dynamic>> get(String path) => _send('GET', path);
  Future<Map<String, dynamic>> post(String path, [Map<String, dynamic>? body]) => _send('POST', path, body);

  Future<Map<String, dynamic>> _send(String method, String path, [Map<String, dynamic>? body]) async {
    final headers = {'Content-Type': 'application/json', if (token != null) 'Authorization': 'Bearer $token'};
    http.Response res;
    try {
      final f = method == 'GET'
          ? _client.get(uri(path), headers: headers)
          : _client.post(uri(path), headers: headers, body: jsonEncode(body ?? const {}));
      res = await f.timeout(const Duration(seconds: 20));
    } catch (_) {
      throw ApiException("Can't reach FoodPeto — check your connection");
    }
    Map<String, dynamic>? data;
    try {
      data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {}
    final error = data?['error'] as String?;
    // Same rule as store.js: a 401 on an authenticated call means the session is gone —
    // except "current password is incorrect" on the change-password form.
    if (res.statusCode == 401 && token != null && (path == '/rpc' || path == '/auth/password') &&
        !RegExp('current password', caseSensitive: false).hasMatch(error ?? '')) {
      onSessionExpired?.call();
    }
    if (res.statusCode < 200 || res.statusCode >= 300) throw ApiException(error ?? 'Request failed (${res.statusCode})', res.statusCode);
    return data ?? const {};
  }

  /// Server-Sent Events stream of revision numbers (GET /api/events).
  Stream<int> events() async* {
    final req = http.Request('GET', uri('/events'))..headers['Accept'] = 'text/event-stream';
    final res = await _client.send(req);
    await for (final line in res.stream.transform(utf8.decoder).transform(const LineSplitter())) {
      if (line.startsWith('data:')) {
        final n = int.tryParse(line.substring(5).trim());
        if (n != null) yield n;
      }
    }
  }

  void close() => _client.close();
}
