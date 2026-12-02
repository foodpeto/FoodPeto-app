import 'package:flutter/material.dart';

import '../common/auth/change_password.dart';
import '../common/auth/login_screen.dart';
import '../admin/admin_app.dart';
import '../common/system_screens.dart';
import '../customer/customer_app.dart';
import '../repositories/app_repository.dart';
import '../rider/rider_app.dart';
import 'app_scope.dart';

/// Chooses what to show from the server's session:
/// not reachable → connection screen; signed out → single login page; temporary password → forced change;
/// customer → pet-parent flow; rider → delivery-partner flow; admin (staff) → kitchen console.
class RoleGate extends StatelessWidget {
  const RoleGate({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context);
    final Widget screen;
    final String key;
    if (!repo.ready) {
      (screen, key) = (const SplashScreen(), 'splash');
    } else if (repo.startupError != null) {
      (screen, key) = (ConnectionScreen(reason: repo.startupError!), 'offline');
    } else if (!repo.signedIn) {
      (screen, key) = (const LoginScreen(), 'login');
    } else if (repo.mustChangePassword) {
      (screen, key) = (const ForcedPasswordScreen(), 'forced');
    } else if (repo.role == AppRole.admin) {
      (screen, key) = (const AdminApp(), 'admin:${repo.session!.email}');
    } else if (repo.role == AppRole.rider) {
      // Keyed by account so nothing carries over between sign-ins.
      (screen, key) = (const RiderApp(), 'rider:${repo.session!.email}');
    } else {
      (screen, key) = (const CustomerApp(), 'customer:${repo.session!.email}');
    }
    return AnimatedSwitcher(duration: const Duration(milliseconds: 250), child: KeyedSubtree(key: ValueKey(key), child: screen));
  }
}
