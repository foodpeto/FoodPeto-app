import 'package:flutter/material.dart';

import 'common/system_screens.dart';
import 'core/theme.dart';
import 'repositories/app_repository.dart';
import 'routing/app_scope.dart';
import 'routing/role_gate.dart';
import 'services/local_store.dart';
import 'services/update_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await LocalStore.open();
  final repo = AppRepository(store);
  final updates = UpdateService(repo.api);
  runApp(FoodPetoApp(repo: repo, updates: updates));
  repo.init();
  updates.start();
}

class FoodPetoApp extends StatefulWidget {
  const FoodPetoApp({super.key, required this.repo, required this.updates});
  final AppRepository repo;
  final UpdateService updates;
  @override
  State<FoodPetoApp> createState() => _FoodPetoAppState();
}

class _FoodPetoAppState extends State<FoodPetoApp> with WidgetsBindingObserver {
  final _nav = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back in the foreground: reconnect live updates, refresh data, check for an app update
  /// (update.js checks on visibilitychange).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !widget.repo.ready || widget.repo.startupError != null) return;
    widget.repo.live.restart();
    widget.repo.refresh(source: ChangeSource.remote).catchError((_) {});
    widget.updates.check();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      repo: widget.repo,
      updates: widget.updates,
      child: MaterialApp(
        title: 'FoodPeto',
        debugShowCheckedModeBanner: false,
        navigatorKey: _nav,
        theme: FP.theme(),
        home: UpdateGate(service: widget.updates, navigatorKey: _nav, child: const RoleGate()),
      ),
    );
  }
}
