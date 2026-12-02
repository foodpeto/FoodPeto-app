import 'package:flutter/material.dart';

import '../common/widgets.dart';
import '../core/format.dart';
import '../core/logic.dart';
import '../core/theme.dart';
import '../routing/app_scope.dart';
import '../services/native_bridge.dart';
import 'admin_logic.dart';
import 'screens/account_screen.dart';
import 'screens/menu_screen.dart';
import 'screens/orders_screen.dart';
import 'screens/partners_screen.dart';

enum AdminTab { orders, partners, menu, account }

/// Staff section of the mobile app — the basic kitchen flow from web/admin: live orders, delivery partners and the
/// weekly menu publisher. Everything else (recipes, offers, customers, vets, staff, settings) stays on the web console.
class AdminApp extends StatefulWidget {
  const AdminApp({super.key});
  @override
  State<AdminApp> createState() => _AdminAppState();
}

class _AdminAppState extends State<AdminApp> {
  AdminTab _tab = AdminTab.orders;
  /// Orders already seen, so only new ones raise the "New order" toast (S.seen).
  Set<String>? _seen;
  late final _repo = AppScope.read(context);

  @override
  void initState() {
    super.initState();
    _repo.addListener(_newOrders);
    WidgetsBinding.instance.addPostFrameCallback((_) => _newOrders());
  }

  @override
  void dispose() {
    _repo.removeListener(_newOrders);
    super.dispose();
  }

  void _newOrders() {
    if (!mounted || _repo.session?.role != 'admin') return;
    final orders = _repo.db.orders;
    if (_seen == null) {
      _seen = orders.map((o) => o.id).toSet();
      return;
    }
    for (final o in orders) {
      if (_seen!.add(o.id)) {
        toast(context, '🔔 New order #${o.id} from ${o.customerName} · ${money(o.total)}', ms: 4000);
        NativeBridge.vibrate(const [200, 100, 200]);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context);
    final db = repo.db;
    final live = liveOrders(db).length;
    final pendingApps = db.riders.where((r) => r.status == 'pending').length;
    final next = db.menus[addWeeks(weekKey(), 1)];
    final nextUnpublished = next == null || !next.published;

    Widget badge(Widget icon, String? label) => label == null ? icon : Badge(label: Text(label), backgroundColor: FP.mustard, child: icon);

    return PopScope(
      canPop: _tab == AdminTab.orders,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _tab = AdminTab.orders);
      },
      child: Scaffold(
        body: Column(children: [
          const AdminTop(),
          OfflineBanner(online: repo.online, text: 'Connection lost — reconnecting…'),
          Expanded(
            // IndexedStack keeps each tab's state (e.g. an unsaved menu draft) while switching tabs.
            child: IndexedStack(index: _tab.index, children: const [
              AdminOrdersScreen(),
              AdminPartnersScreen(),
              AdminMenuScreen(),
              AdminAccountScreen(),
            ]),
          ),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab.index,
          backgroundColor: Colors.white,
          indicatorColor: FP.sage,
          onDestinationSelected: (i) => setState(() => _tab = AdminTab.values[i]),
          destinations: [
            NavigationDestination(icon: badge(const Icon(Icons.receipt_long_outlined), live > 0 ? '$live' : null), label: 'Live orders'),
            NavigationDestination(icon: badge(const Icon(Icons.two_wheeler_outlined), pendingApps > 0 ? '$pendingApps' : null), label: 'Partners'),
            NavigationDestination(icon: badge(const Icon(Icons.calendar_month_outlined), nextUnpublished ? '!' : null), label: 'Weekly menu'),
            const NavigationDestination(icon: Icon(Icons.person_outline), label: 'Account'),
          ],
        ),
      ),
    );
  }
}

/// Dark header: logo, kitchen open/closed switch and today's numbers (sidebar + topbar of the web console).
class AdminTop extends StatelessWidget {
  const AdminTop({super.key});
  @override
  Widget build(BuildContext context) {
    final db = AppScope.of(context).db;
    final s = db.settings;
    final today = db.orders.where((o) => isToday(o.createdAt) && o.status != 'cancelled').length;
    final approved = db.riders.where((r) => r.status == 'approved').toList();
    final online = approved.where((r) => r.online).length;
    final onRoad = db.orders.where((o) => o.status == 'out').length;
    Widget stat(String v, String l) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: .08), borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(v, style: FP.display(22, color: FP.creamSoft)),
              Text(l, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: FP.creamSoft.withValues(alpha: .8), fontWeight: FontWeight.w700)),
            ]),
          ),
        );
    return Container(
      color: FP.pineDeep,
      padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 12, 16, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Logo(suffix: 'Admin', light: true, size: 18),
          const Spacer(),
          KitchenSwitch(open: s.kitchenOpen),
        ]),
        const SizedBox(height: 6),
        Text('${db.session?.staffName ?? 'Staff'} · ${_cap(staffRole(db))} · ${s.city}',
            style: TextStyle(fontSize: 12, color: FP.creamSoft.withValues(alpha: .75), fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        Row(children: [
          stat('$today', "Today's orders"),
          const SizedBox(width: 8),
          stat('$online / ${approved.length}', 'Online now'),
          const SizedBox(width: 8),
          stat('$onRoad', 'On the road'),
        ]),
      ]),
    );
  }

  static String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

/// "● Kitchen open / ○ Kitchen closed" (A.kitchen) — pauses same-day orders; pre-orders still allowed.
class KitchenSwitch extends StatelessWidget {
  const KitchenSwitch({super.key, required this.open});
  final bool open;
  @override
  Widget build(BuildContext context) => Material(
        color: open ? const Color(0xFF4E7A48) : Colors.white.withValues(alpha: .1),
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () async {
            final ok = await runAction(context, () async {
              await AppScope.admin(context).setKitchenOpen(!open);
              return true;
            });
            if (ok == true && context.mounted) toast(context, !open ? 'Kitchen is open for orders' : 'Kitchen closed — same-day orders paused');
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Text(open ? '● Kitchen open' : '○ Kitchen closed',
                style: const TextStyle(color: FP.creamSoft, fontWeight: FontWeight.w900, fontSize: 13)),
          ),
        ),
      );
}
