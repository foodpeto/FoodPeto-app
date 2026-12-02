import 'dart:async';

import 'package:flutter/foundation.dart';

import 'api_client.dart';

/// Watches the server revision and calls [onChange] when it differs from [currentRev]
/// (same idea as web/shared/store.js: SSE on phones, polling where streaming isn't available).
class LiveUpdates {
  LiveUpdates({required this.api, required this.currentRev, required this.onChange, required this.onOnline});

  final ApiClient api;
  final int Function() currentRev;
  final Future<void> Function() onChange;
  final void Function(bool online) onOnline;

  StreamSubscription<int>? _sse;
  Timer? _poll, _retry, _debounce;
  bool _stopped = false;

  void start() {
    _stopped = false;
    if (kIsWeb) {
      // package:http buffers responses on web, so poll the tiny health endpoint instead.
      _poll = Timer.periodic(const Duration(seconds: 4), (_) async {
        try {
          final h = await api.get('/health');
          onOnline(true);
          _seen((h['rev'] as num).toInt());
        } catch (_) {
          onOnline(false);
        }
      });
    } else {
      _connect();
    }
  }

  /// Reconnect now (e.g. after the server address changed or the app came to the foreground).
  void restart() {
    stop();
    start();
  }

  void _seen(int rev) {
    if (rev == currentRev()) return;
    // Coalesce bursts of events into one fetch (store.js uses 60 ms).
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 60), () async {
      try {
        await onChange();
      } catch (_) {}
    });
  }

  void _connect() {
    if (_stopped) return;
    _sse = api.events().listen(
      (rev) {
        onOnline(true);
        _seen(rev);
      },
      onError: (_) => _reconnect(),
      onDone: _reconnect,
      cancelOnError: true,
    );
  }

  void _reconnect() {
    if (_stopped) return;
    onOnline(false);
    _sse?.cancel();
    _retry?.cancel();
    _retry = Timer(const Duration(seconds: 2), _connect); // server sends retry: 2000
  }

  void stop() {
    _stopped = true;
    _sse?.cancel();
    _poll?.cancel();
    _retry?.cancel();
    _debounce?.cancel();
  }
}
