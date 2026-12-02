import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../routing/app_scope.dart';
import '../services/update_service.dart';
import 'widgets.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            PawMark(size: 64),
            SizedBox(height: 14),
            Text('Loading FoodPeto…', style: TextStyle(fontWeight: FontWeight.w800, color: FP.inkSoft)),
          ]),
        ),
      );
}

/// "Can't reach FoodPeto" with Try again and a server address field — same as the old Android shell's offline page.
class ConnectionScreen extends StatefulWidget {
  const ConnectionScreen({super.key, required this.reason});
  final String reason;
  @override
  State<ConnectionScreen> createState() => _ConnectionScreenState();
}

class _ConnectionScreenState extends State<ConnectionScreen> {
  late final TextEditingController _server = TextEditingController(text: AppScope.read(context).server);

  @override
  void dispose() {
    _server.dispose();
    super.dispose();
  }

  bool get _local => RegExp(r'https?://(192\.168|10\.|172\.(1[6-9]|2\d|3[01])|localhost)').hasMatch(AppScope.read(context).server);

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.read(context);
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(22, 40, 22, 30), children: [
          const Center(child: Text('🐾', style: TextStyle(fontSize: 60))),
          const SizedBox(height: 10),
          Text("Can't reach FoodPeto", textAlign: TextAlign.center, style: FP.display(26)),
          const SizedBox(height: 6),
          const Text('Check your internet / Wi-Fi connection and try again.', textAlign: TextAlign.center, style: FP.small),
          if (_local) ...[
            const SizedBox(height: 16),
            const FpCard(
              child: Text.rich(TextSpan(style: TextStyle(fontSize: 14), children: [
                TextSpan(text: 'Using the test server on a PC?\n', style: TextStyle(fontWeight: FontWeight.w800)),
                TextSpan(text: '• Phone and PC must be on the same Wi-Fi\n• node server.js must be running on the PC\n• Windows Firewall must allow Node.js / port 5173'),
              ])),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(onPressed: repo.retry, style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)), child: const Text('Try again')),
          const SizedBox(height: 26),
          TextField(controller: _server, keyboardType: TextInputType.url, autocorrect: false, decoration: const InputDecoration(labelText: 'Server address')),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: () => repo.setServer(_server.text), child: const Text('Save & connect')),
          const SizedBox(height: 14),
          Text(widget.reason, textAlign: TextAlign.center, style: FP.tiny.copyWith(color: FP.inkFaint)),
        ]),
      ),
    );
  }
}

/// Shows the APK update dialog when [UpdateService] has an offer (web/shared/update.js appModal()).
class UpdateGate extends StatefulWidget {
  const UpdateGate({super.key, required this.service, required this.navigatorKey, required this.child});
  final UpdateService service;
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;
  @override
  State<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends State<UpdateGate> {
  UpdateOffer? _showing;

  @override
  void initState() {
    super.initState();
    widget.service.addListener(_changed);
  }

  @override
  void dispose() {
    widget.service.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    final o = widget.service.offer;
    if (o == null || identical(o, _showing)) return;
    _showing = o;
    WidgetsBinding.instance.addPostFrameCallback((_) => _open(o));
  }

  Future<void> _open(UpdateOffer o) async {
    final nav = widget.navigatorKey.currentState;
    if (nav == null) {
      _showing = null;
      return;
    }
    await showModalBottomSheet<void>(
      context: nav.context,
      isDismissible: !o.forced,
      enableDrag: !o.forced,
      isScrollControlled: true,
      builder: (c) => PopScope(
        canPop: !o.forced,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Center(child: Text('🐾', style: TextStyle(fontSize: 54))),
            Text(o.forced ? 'Update required' : 'Update available', textAlign: TextAlign.center, style: FP.display(24)),
            const SizedBox(height: 4),
            Text('Version ${o.release.versionName} · you have ${o.installedName}', textAlign: TextAlign.center, style: FP.small.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            if (o.release.notes.isEmpty)
              const Text('Bug fixes and improvements.', textAlign: TextAlign.center)
            else
              for (final n in o.release.notes) Text('•  $n', style: const TextStyle(color: FP.inkSoft, fontWeight: FontWeight.w700, height: 1.6)),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () async {
                await widget.service.install();
                if (!o.forced && c.mounted) Navigator.pop(c);
              },
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              child: Text('Update now${o.release.sizeMB != null ? ' · ${o.release.sizeMB} MB' : ''}'),
            ),
            if (!o.forced) ...[
              const SizedBox(height: 8),
              OutlinedButton(onPressed: () => Navigator.pop(c), child: const Text('Later')),
            ],
            const SizedBox(height: 10),
            const Text('If Android asks, allow FoodPeto to install apps — this is only used for FoodPeto updates.', textAlign: TextAlign.center, style: FP.tiny),
          ]),
        ),
      ),
    );
    if (!o.forced) widget.service.later();
    _showing = null;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
