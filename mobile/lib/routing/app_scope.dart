import 'package:flutter/widgets.dart';

import '../repositories/admin_repository.dart';
import '../repositories/app_repository.dart';
import '../repositories/customer_repository.dart';
import '../repositories/rider_repository.dart';
import '../services/local_store.dart';
import '../services/update_service.dart';

/// Makes the app's single [AppRepository] (and the services around it) available to every screen,
/// and rebuilds dependants when the server data changes.
class AppScope extends InheritedNotifier<AppRepository> {
  AppScope({super.key, required AppRepository repo, required this.updates, required super.child})
      : customers = CustomerRepository(repo),
        riders = RiderRepository(repo),
        admins = AdminRepository(repo),
        super(notifier: repo);

  final UpdateService updates;
  final CustomerRepository customers;
  final RiderRepository riders;
  final AdminRepository admins;

  static AppScope _scope(BuildContext c, {bool listen = true}) =>
      (listen ? c.dependOnInheritedWidgetOfExactType<AppScope>() : c.getInheritedWidgetOfExactType<AppScope>())!;

  /// Repository + subscribe to changes.
  static AppRepository of(BuildContext c) => _scope(c).notifier!;
  /// Repository without subscribing (for handlers).
  static AppRepository read(BuildContext c) => _scope(c, listen: false).notifier!;
  static CustomerRepository customer(BuildContext c) => _scope(c, listen: false).customers;
  static RiderRepository rider(BuildContext c) => _scope(c, listen: false).riders;
  static AdminRepository admin(BuildContext c) => _scope(c, listen: false).admins;
  static UpdateService updatesOf(BuildContext c) => _scope(c, listen: false).updates;
  static LocalStore store(BuildContext c) => read(c).store;
}
