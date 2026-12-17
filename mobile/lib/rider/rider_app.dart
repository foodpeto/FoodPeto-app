import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../common/widgets.dart';
import '../core/constants.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../models/order.dart';
import '../models/snapshot.dart';
import '../routing/app_scope.dart';
import '../services/native_bridge.dart';
import 'rider_logic.dart';
import 'screens/earnings_screen.dart';
import 'screens/history_screen.dart';
import 'screens/home_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/review_screen.dart';

enum RiderTab { home, earnings, history, profile }

/// Delivery-partner section (web/rider/app.js): review screen until approved, then the tabbed app
/// with the live delivery-request popup.
class RiderApp extends StatefulWidget {
  const RiderApp({super.key});
  @override
  State<RiderApp> createState() => RiderAppState();
}

class RiderAppState extends State<RiderApp> {
  RiderTab _tab = RiderTab.home;

  // ---- offer popup (kept outside the screens so live refreshes don't reset it) ----
  String? _offerId;
  int _left = kOfferSeconds;
  Timer? _timer;
  /// Ticked items per order (S.checked) — survives live refreshes.
  final Map<String, Set<int>> checked = {};

  late final _repo = AppScope.read(context);

  @override
  void initState() {
    super.initState();
    _repo.addListener(_checkOffers);
    _repo.addListener(_checkLostPets);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkOffers());
  }

  @override
  void dispose() {
    _repo.removeListener(_checkOffers);
    _repo.removeListener(_checkLostPets);
    _timer?.cancel();
    super.dispose();
  }

  /// A new lost-pet report in the partner's own area → toast + buzz, once per report.
  Set<String>? _seenLost;
  void _checkLostPets() {
    if (!mounted) return;
    final near = _repo.db.lostPets.where((p) => p.near).toList();
    final seen = _seenLost;
    _seenLost = {for (final p in near) p.id};
    if (seen == null) return;
    for (final p in near.where((p) => !seen.contains(p.id))) {
      toast(context, '🐾 Lost ${p.species == 'cat' ? 'cat' : p.species == 'dog' ? 'dog' : 'pet'} near you: ${p.petName} — last seen ${p.lastSeen}', ms: 6000);
      NativeBridge.vibrate(const [150, 80, 150]);
    }
  }

  void _closeOffer() {
    _timer?.cancel();
    _timer = null;
    if (_offerId != null && mounted) setState(() => _offerId = null);
    _offerId = null;
  }

  /// checkOffers(): show the oldest open request while on duty with no active delivery.
  void _checkOffers() {
    if (!mounted) return;
    final db = _repo.db;
    final me = riderMe(db);
    if (me == null || !me.approved || !me.online || myActive(db, me.id) != null) {
      if (_offerId != null) _closeOffer();
      return;
    }
    if (_offerId != null) {
      final o = db.order(_offerId!);
      if (o == null || o.riderId != null || !['cooking', 'ready'].contains(o.status)) {
        _closeOffer();
        if (o == null) toast(context, 'Order taken by another partner');
      } else {
        return;
      }
    }
    final next = offers(db).firstOrNull;
    if (next != null) {
      showOffer(next);
      NativeBridge.vibrate(const [200, 100, 200]);
    }
  }

  void showOffer(Order o) {
    _timer?.cancel();
    setState(() {
      _offerId = o.id;
      _left = kOfferSeconds;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _left -= 1);
      if (_left <= 0) {
        final id = _offerId;
        _closeOffer();
        if (id != null) AppScope.rider(context).declineOrder(id).catchError((_) {});
        toast(context, 'Request timed out');
      }
    });
  }

  Future<void> _accept(String id) async {
    _closeOffer();
    final ok = await runAction(context, () async {
      await AppScope.rider(context).acceptOrder(id);
      return true;
    });
    if (ok == true && mounted) {
      setState(() => _tab = RiderTab.home);
      toast(context, '✅ Order accepted — head to the kitchen');
    }
  }

  Future<void> _reject(String id) async {
    _closeOffer();
    await runAction(context, () => AppScope.rider(context).declineOrder(id));
  }

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context);
    final me = riderMe(repo.db);
    if (me == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (!me.approved) return ReviewScreen(rider: me);
    final offer = _offerId == null ? null : repo.db.order(_offerId!);

    return RiderScope(
      state: this,
      child: PopScope(
        canPop: _tab == RiderTab.home && offer == null,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && offer == null) setState(() => _tab = RiderTab.home);
        },
        child: Stack(children: [
          Scaffold(
          body: Column(children: [
            RiderTop(me: me),
            OfflineBanner(online: repo.online, text: 'Reconnecting…'),
            Expanded(
              child: switch (_tab) {
                RiderTab.home => const RiderHomeScreen(),
                RiderTab.earnings => const EarningsScreen(),
                RiderTab.history => const HistoryScreen(),
                RiderTab.profile => const RiderProfileScreen(),
              },
            ),
          ]),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab.index,
            backgroundColor: Colors.white,
            indicatorColor: FP.sage,
            onDestinationSelected: (i) => setState(() => _tab = RiderTab.values[i]),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.two_wheeler_outlined), label: 'Home'),
              NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), label: 'Earnings'),
              NavigationDestination(icon: Icon(Icons.receipt_long_outlined), label: 'Trips'),
              NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profile'),
            ],
          ),
          ),
          if (offer != null)
            Positioned.fill(
              child: Material(
                color: const Color(0xBF141E16),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: _OfferCard(o: offer, left: _left, kitchen: kitchenName(repo.db), onAccept: () => _accept(offer.id), onReject: () => _reject(offer.id)),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Lets rider screens reach the popup / checklist state.
class RiderScope extends InheritedWidget {
  const RiderScope({super.key, required this.state, required super.child});
  final RiderAppState state;
  static RiderAppState of(BuildContext c) => c.getInheritedWidgetOfExactType<RiderScope>()!.state;
  @override
  bool updateShouldNotify(RiderScope old) => false;
}

/// Show a request from the "Waiting for a partner" list (A['show-offer']).
void showRiderOffer(BuildContext context, Order o) => RiderScope.of(context).showOffer(o);
Map<String, Set<int>> riderChecked(BuildContext context) => RiderScope.of(context).checked;

/// Dark header with duty switch and today's earnings / trips / rating (Top()).
class RiderTop extends StatelessWidget {
  const RiderTop({super.key, required this.me});
  final Rider me;
  @override
  Widget build(BuildContext context) {
    final db = AppScope.of(context).db;
    final t = todayStats(db, me.id);
    Widget stat(String v, String l) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: .08), borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(v, style: FP.display(22, color: FP.creamSoft)),
              Text(l, style: TextStyle(fontSize: 11.5, color: FP.creamSoft.withValues(alpha: .8), fontWeight: FontWeight.w700)),
            ]),
          ),
        );
    return Container(
      color: FP.pineDeep,
      padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 12, 16, 18),
      child: Column(children: [
        Row(children: [
          const Logo(suffix: 'Partner', light: true, size: 18),
          const Spacer(),
          DutySwitch(online: me.online),
        ]),
        const SizedBox(height: 14),
        Row(children: [stat(money(t.earned), "Today's earnings"), const SizedBox(width: 8), stat('${t.trips}', 'Trips'), const SizedBox(width: 8), stat('${me.rating}★', 'Rating')]),
      ]),
    );
  }
}

class DutySwitch extends StatelessWidget {
  const DutySwitch({super.key, required this.online});
  final bool online;
  @override
  Widget build(BuildContext context) => Material(
        color: online ? const Color(0xFF4E7A48) : Colors.white.withValues(alpha: .1),
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => toggleDuty(context, online),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(online ? 'ON DUTY' : 'OFF DUTY', style: const TextStyle(color: FP.creamSoft, fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: .8)),
              IgnorePointer(
                child: Switch(
                  value: online,
                  onChanged: (_) {},
                  thumbColor: WidgetStateProperty.all(Colors.white),
                  trackColor: WidgetStateProperty.all(online ? FP.gold : Colors.white.withValues(alpha: .25)),
                ),
              ),
            ]),
          ),
        ),
      );
}

/// A.duty()
Future<void> toggleDuty(BuildContext context, bool online) async {
  final ok = await runAction(context, () async {
    await AppScope.rider(context).setOnline(!online);
    return true;
  });
  if (ok == true && context.mounted) toast(context, online ? 'You are off duty' : 'You are on duty — looking for orders 🛵');
}

/// New delivery request with a 30-second countdown ring (showOffer()).
class _OfferCard extends StatelessWidget {
  const _OfferCard({required this.o, required this.left, required this.kitchen, required this.onAccept, required this.onReject});
  final Order o;
  final int left;
  final String kitchen;
  final VoidCallback onAccept, onReject;
  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(color: FP.creamSoft, borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
        padding: EdgeInsets.fromLTRB(18, 20, 18, 24 + MediaQuery.paddingOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Eyebrow('New delivery request'), Text('#${o.id}', style: FP.display(24))])),
            SizedBox(
              width: 64,
              height: 64,
              child: Stack(alignment: Alignment.center, children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(value: max(0, left) / kOfferSeconds, strokeWidth: 5, color: FP.mustard, backgroundColor: FP.line, strokeCap: StrokeCap.round),
                ),
                Text('$left', style: FP.display(20)),
              ]),
            ),
          ]),
          const SizedBox(height: 10),
          Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: 10, children: [
            Text(money(o.pay), style: FP.display(40, color: FP.pine)),
            Text('est. earnings · ${(o.address.km * 2).toStringAsFixed(1)} km round trip', style: FP.small),
          ]),
          RouteStops(stops: [
            ('Pickup · $kitchen', statusOf(o.status).label, false),
            ('Drop · ${o.address.area}', '${o.address.km} km · ${o.slot}', true),
          ]),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FpChip('${o.itemCount} items'),
            FpChip(o.cashOnDelivery ? '💵 Collect cash' : '✅ Prepaid'),
            const FpChip('🧊 Keep upright'),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)), onPressed: onReject, child: const Text('Reject')),
            const SizedBox(width: 10),
            Expanded(child: FilledButton(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)), onPressed: onAccept, child: const Text('Accept order'))),
          ]),
        ]),
      );
}

/// Pickup → drop route with dots (.route .stop).
class RouteStops extends StatelessWidget {
  const RouteStops({super.key, required this.stops});
  final List<(String title, String sub, bool drop)> stops;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(children: [
          for (var i = 0; i < stops.length; i++)
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SizedBox(
                  width: 18,
                  child: Column(children: [
                    if (i > 0) Container(width: 2, height: 8, color: FP.line) else const SizedBox(height: 8),
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: stops[i].$3 ? FP.mustard : FP.pine,
                        shape: stops[i].$3 ? BoxShape.rectangle : BoxShape.circle,
                        borderRadius: stops[i].$3 ? BorderRadius.circular(3) : null,
                      ),
                    ),
                    if (i < stops.length - 1) Expanded(child: Container(width: 2, color: FP.line)),
                  ]),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(stops[i].$1, style: FP.bold), Text(stops[i].$2, style: FP.small)]),
                  ),
                ),
              ]),
            ),
        ]),
      );
}

String fmtTrip(int at) => '${fmtDay(at)}, ${fmtTime(at)}';
