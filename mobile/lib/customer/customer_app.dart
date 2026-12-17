import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../common/widgets.dart';
import '../core/constants.dart';
import '../core/format.dart';
import '../core/logic.dart';
import '../core/theme.dart';
import '../repositories/app_repository.dart';
import '../routing/app_scope.dart';
import 'customer_controller.dart';
import 'screens/cart_screen.dart';
import 'screens/helpline_screen.dart';
import 'screens/home_screen.dart';
import 'screens/menu_screen.dart';
import 'screens/orders_screen.dart';
import 'screens/pet_form.dart';
import 'screens/plans_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/refer_screen.dart';
import 'screens/search_screen.dart';
import 'screens/track_screen.dart';
import 'screens/accessories_screen.dart';
import 'screens/services_screen.dart';
import 'screens/vets_screen.dart';

/// Pet-parent section. Owns the customer state and its own navigator so pushed screens
/// (search, cart, track, plans, vets) stay inside the customer section.
class CustomerApp extends StatefulWidget {
  const CustomerApp({super.key});
  @override
  State<CustomerApp> createState() => _CustomerAppState();
}

class _CustomerAppState extends State<CustomerApp> {
  late final CustomerController _c = CustomerController(AppScope.store(context));
  final _nav = GlobalKey<NavigatorState>();
  late final AppRepository _repo = AppScope.read(context);
  Map<String, String> _statuses = {};
  int? _freeMeals;

  @override
  void initState() {
    super.initState();
    CustomerShell.tab.value = CustomerTab.home;
    _snap();
    _repo.addListener(_onData);
  }

  @override
  void dispose() {
    _repo.removeListener(_onData);
    _c.dispose();
    super.dispose();
  }

  void _snap() {
    _statuses = {for (final o in _repo.db.orders) o.id: o.status};
    _freeMeals = _repo.db.referral.available;
  }

  /// Live notifications for changes made elsewhere (kitchen, partner) — as in web/customer/app.js api.subscribe().
  void _onData() {
    if (_repo.lastSource == ChangeSource.remote) {
      for (final o in _repo.db.orders) {
        final before = _statuses[o.id];
        if (before != null && before != o.status) {
          final s = statusOf(o.status);
          toast(context, '${s.icon} #${o.id}: ${s.label}', ms: 3500);
        }
      }
      if (_freeMeals != null && _repo.db.referral.available > _freeMeals!) toast(context, '🎁 You earned a free meal from referrals!', ms: 4000);
    }
    _snap();
  }

  @override
  Widget build(BuildContext context) {
    final db = AppScope.of(context).db;
    final me = db.customers.firstOrNull;
    final Widget body;
    if (me == null) {
      body = const Scaffold(body: Center(child: Text('🐾 Loading…', style: TextStyle(fontWeight: FontWeight.w800))));
    } else if (me.pets.isEmpty) {
      body = const Scaffold(body: SafeArea(child: PetFormPage(onboarding: true)));
    } else {
      body = NavigatorPopHandler(
        onPopWithResult: (_) => _nav.currentState?.maybePop(),
        child: Navigator(
          key: _nav,
          onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => const CustomerShell()),
        ),
      );
    }
    return CustomerScope(controller: _c, child: body);
  }
}

// ---------------- navigation helpers (the web app's #/routes) ----------------
void openSearch(BuildContext context, [String? cat]) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SearchScreen(cat: cat)));
void openCart(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen()));
void openTrack(BuildContext context, String id) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrackScreen(id: id)));
void openPlans(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PlansScreen()));
void openVets(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const VetsScreen()));
void openHelpline(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HelplineScreen()));
void openAccessories(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AccessoriesScreen()));
void openServices(BuildContext context, ServiceKind kind) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ServicesScreen(kind)));

/// Switch to a bottom-nav tab from anywhere in the customer section (closes pushed screens).
void goTab(BuildContext context, CustomerTab tab) {
  Navigator.of(context).popUntil((r) => r.isFirst);
  CustomerShell.tab.value = tab;
}

enum CustomerTab { home, menu, refer, orders, profile }

/// Bottom navigation + floating "track" and "cart" bars (bottomNav() + floating()).
class CustomerShell extends StatelessWidget {
  const CustomerShell({super.key});
  static final tab = ValueNotifier(CustomerTab.home);

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context);
    return ValueListenableBuilder(
      valueListenable: tab,
      builder: (context, t, _) => PopScope(
        canPop: t == CustomerTab.home,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) tab.value = CustomerTab.home;
        },
        child: Scaffold(
          body: Column(children: [
            OfflineBanner(online: repo.online),
            Expanded(
              child: switch (t) {
                CustomerTab.home => const HomeScreen(),
                CustomerTab.menu => const MenuScreen(),
                CustomerTab.refer => const ReferScreen(),
                CustomerTab.orders => const OrdersScreen(),
                CustomerTab.profile => const ProfileScreen(),
              },
            ),
          ]),
          bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
            const FloatingBars(),
            _BottomNav(current: t),
          ]),
        ),
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.current});
  final CustomerTab current;
  @override
  Widget build(BuildContext context) {
    final db = AppScope.of(context).db;
    final live = db.orders.where((o) => o.isActive).length;
    final hasFree = db.referral.available > 0;
    Widget item(CustomerTab t, IconData icon, String label, {String? badge}) {
      final on = t == current;
      return Expanded(
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            CustomerShell.tab.value = t;
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Badge(
                isLabelVisible: badge != null,
                label: Text(badge ?? ''),
                backgroundColor: FP.mustard,
                child: Icon(icon, color: on ? FP.pine : FP.inkFaint, size: 22),
              ),
              const SizedBox(height: 3),
              Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: on ? FP.pine : FP.inkFaint)),
            ]),
          ),
        ),
      );
    }

    return Material(
      color: Colors.white,
      child: SafeArea(
        top: false,
        child: Container(
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: FP.line))),
          child: Row(children: [
            item(CustomerTab.home, Icons.home_outlined, 'Home'),
            item(CustomerTab.menu, Icons.ramen_dining_outlined, 'Weekly menu'),
            item(CustomerTab.refer, Icons.card_giftcard_outlined, 'Refer & earn', badge: hasFree ? '🎁' : null),
            item(CustomerTab.orders, Icons.receipt_long_outlined, 'Orders', badge: live > 0 ? '$live' : null),
            item(CustomerTab.profile, Icons.person_outline, 'Account'),
          ]),
        ),
      ),
    );
  }
}

/// "Track" bar for a live order and "View cart" bar (floating()).
class FloatingBars extends StatelessWidget {
  const FloatingBars({super.key, this.showTrack = true, this.showCart = true});
  final bool showTrack, showCart;
  @override
  Widget build(BuildContext context) {
    final db = AppScope.of(context).db;
    final c = CustomerScope.of(context);
    final orders = [...db.orders]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final live = orders.where((o) => o.isActive).firstOrNull;
    final count = c.cartCount;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (showTrack && live != null)
        _Bar(
          color: Colors.white,
          onTap: () => openTrack(context, live.id),
          child: Row(children: [
            Text(statusOf(live.status).icon, style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(statusOf(live.status).label, style: FP.bold),
                Text(statusOf(live.status).cust, maxLines: 1, overflow: TextOverflow.ellipsis, style: FP.small),
              ]),
            ),
            const Text('Track ›', style: TextStyle(color: FP.pine, fontWeight: FontWeight.w800, fontSize: 13)),
          ]),
        ),
      if (showCart && count > 0 && c.cart.week != null && c.cart.day != null)
        _Bar(
          color: FP.pine,
          onTap: () => openCart(context),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('$count item${count > 1 ? 's' : ''} | ${money(c.quoteFor(db).subtotal)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                Text('For ${kDayNames[c.cart.day]} · ${fmtDay(dateOf(c.cart.week!, c.cart.day!))}', style: TextStyle(color: Colors.white.withValues(alpha: .8), fontSize: 12, fontWeight: FontWeight.w700)),
              ]),
            ),
            const Text('View cart ›', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
          ]),
        ),
    ]);
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.child, required this.color, required this.onTap});
  final Widget child;
  final Color color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: Material(
          color: color,
          elevation: 6,
          shadowColor: const Color(0x403D5C3A),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), child: child),
          ),
        ),
      );
}
