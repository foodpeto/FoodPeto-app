import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../common/widgets.dart';
import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/order.dart';
import '../../routing/app_scope.dart';
import '../rider_app.dart';
import '../rider_logic.dart';
import 'lost_screen.dart';

/// Partner home (Home()): current delivery task, or off-duty / looking-for-orders with the waiting list.
class RiderHomeScreen extends StatelessWidget {
  const RiderHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final db = AppScope.of(context).db;
    final me = riderMe(db)!;
    final active = myActive(db, me.id);
    if (active != null) {
      return ListView(padding: const EdgeInsets.only(bottom: 30), children: [TaskCard(o: active), const RiderLostAlerts(compact: true)]);
    }
    if (!me.online) {
      return ListView(
        children: [
          EmptyState(
            emoji: '😴',
            title: "You're off duty",
            text: 'Go on duty to receive delivery requests from the FoodPeto kitchen.',
            action: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
              onPressed: () => toggleDuty(context, false),
              child: const Text('Go on duty'),
            ),
          ),
          const RiderLostAlerts(),
          const _Tips(),
        ],
      );
    }
    final waiting = offers(db);
    final area = kitchenName(db).split('·');
    return ListView(
      padding: const EdgeInsets.only(bottom: 30),
      children: [
        const _Radar(),
        Text('Looking for orders…', textAlign: TextAlign.center, style: FP.display(21)),
        const SizedBox(height: 4),
        Text('Stay near ${area.length > 1 ? area[1].trim() : 'the kitchen'} for faster pickups', textAlign: TextAlign.center, style: FP.small),
        if (waiting.isNotEmpty) ...[
          Padding(padding: const EdgeInsets.fromLTRB(16, 20, 16, 8), child: Eyebrow('Waiting for a partner (${waiting.length})')),
          for (final o in waiting)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: FpCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                onTap: () => showRiderOffer(context, o),
                child: Row(
                  children: [
                    Text(statusOf(o.status).icon, style: const TextStyle(fontSize: 24)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('#${o.id} · ${o.address.area}', style: FP.bold),
                          Text('${o.address.km} km · ${o.itemCount} items · ${statusOf(o.status).short}', style: FP.small),
                        ],
                      ),
                    ),
                    Text(
                      money(o.pay),
                      style: const TextStyle(color: FP.pine, fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
              ),
            ),
        ],
        const RiderLostAlerts(),
        const _Tips(),
      ],
    );
  }
}

class _Tips extends StatelessWidget {
  const _Tips();
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.fromLTRB(16, 20, 16, 0),
    child: FpCard(
      color: FP.mustardSoft,
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('🧊 Fresh-food handling', style: FP.bold),
          SizedBox(height: 4),
          Text('Keep bowls upright in the insulated bag. Never stack heavy items on top. Deliver within 30 minutes of pickup.', style: FP.small),
        ],
      ),
    ),
  );
}

class _Radar extends StatefulWidget {
  const _Radar();
  @override
  State<_Radar> createState() => _RadarState();
}

class _RadarState extends State<_Radar> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 240,
    child: Center(
      child: SizedBox(
        width: 200,
        height: 200,
        child: AnimatedBuilder(
          animation: _a,
          builder: (_, _) => Stack(
            alignment: Alignment.center,
            children: [
              for (final off in [0.0, .5])
                Builder(
                  builder: (_) {
                    final t = (_a.value + off) % 1;
                    return Transform.scale(
                      scale: .45 + t * .55,
                      child: Opacity(
                        opacity: (1 - t) * .9,
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: FP.pineSoft, width: 2),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              Container(
                width: 86,
                height: 86,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: FP.pine,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: Color(0x1F3D5C3A), blurRadius: 32, offset: Offset(0, 8))],
                ),
                child: const Text('🛵', style: TextStyle(fontSize: 40)),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The 3-step delivery task (Task()): 1 go to kitchen → 2 check items & pick up → 3 deliver with OTP.
class TaskCard extends StatefulWidget {
  const TaskCard({super.key, required this.o});
  final Order o;
  @override
  State<TaskCard> createState() => _TaskCardState();
}

class _TaskCardState extends State<TaskCard> {
  final _otp = TextEditingController();
  final _focus = FocusNode();
  bool _busy = false;

  @override
  void dispose() {
    _otp.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<bool> _run(Future<void> Function() fn) async {
    setState(() => _busy = true);
    final ok = await runAction(context, () async {
      await fn();
      return true;
    });
    if (mounted) setState(() => _busy = false);
    return ok == true;
  }

  Future<void> _deliver() async {
    final o = widget.o;
    final code = _otp.text;
    if (code.length < 4) return toast(context, 'Enter the 4-digit OTP');
    // Once delivered this task card goes away, so show the confirmation on the app's navigator.
    final navCtx = Navigator.of(context).context;
    setState(() => _busy = true);
    final res = await runAction(context, () => AppScope.rider(context).deliver(o.id, code));
    if (res != null && navCtx.mounted) return _delivered(navCtx, o, (res['pay'] as num?)?.toInt() ?? o.pay);
    if (!mounted) return;
    setState(() => _busy = false);
    if (res == null) {
      _otp.clear(); // wrong OTP → clear and try again (web clears the inputs)
      _focus.requestFocus();
    }
  }

  static Future<void> _delivered(BuildContext context, Order o, int pay) {
    return showFpSheet(
      context,
      (ctx, _) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          children: [
            const Text('🎉', style: TextStyle(fontSize: 64)),
            Text('Delivered!', style: FP.display(26)),
            const SizedBox(height: 6),
            Text('#${o.id} to ${o.customerName}', style: FP.small),
            const SizedBox(height: 10),
            Text('+${money(pay)}', style: FP.display(40, color: FP.pine)),
            const Text("Added to today's earnings", style: FP.small),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Find next order'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final db = AppScope.of(context).db;
    final o = widget.o;
    final kitchen = kitchenName(db);
    final step = o.status == 'out'
        ? 3
        : o.arrivedAt != null
        ? 2
        : 1;

    Widget header(String t, String sub) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Eyebrow('Step $step of 3 · #${o.id}'),
              const SizedBox(height: 2),
              Text(t, style: FP.display(22)),
              Text(sub, style: FP.small),
            ],
          ),
        ),
        FpBadge(money(o.pay), tone: Tone.mustard, fontSize: 13),
      ],
    );
    Widget notes(bool forRider) => Column(
      children: [
        for (final (t, danger) in insNotes(o, forRider: forRider))
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: danger ? FP.dangerSoft : FP.creamSoft,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: danger ? Colors.transparent : FP.line),
            ),
            child: Text(
              t,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: danger ? FP.danger : FP.ink),
            ),
          ),
      ],
    );
    Widget cashBox(String t, {bool prepaid = false}) => Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: prepaid ? FP.sage : FP.mustardSoft, borderRadius: BorderRadius.circular(14)),
      child: Text(
        t,
        style: TextStyle(fontWeight: FontWeight.w800, color: prepaid ? FP.pine : FP.mustardDeep),
      ),
    );

    final Widget body;
    if (step == 1) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header('Go to the kitchen', 'Pick up a fresh FoodPeto order'),
          RouteStops(stops: [(kitchen, 'Pickup · ${statusOf(o.status).label}', false), (o.address.area, 'Drop · ${o.address.km} km', true)]),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => launchUrl(mapsLink(kitchen), mode: LaunchMode.externalApplication),
                  icon: const Icon(Icons.navigation_outlined, size: 18),
                  label: const Text('Navigate'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: _busy
                      ? null
                      : () async {
                          if (await _run(() => AppScope.rider(context).markArrived(o.id)) && context.mounted) toast(context, 'Marked arrived at the kitchen');
                        },
                  child: const Text('Arrived at kitchen'),
                ),
              ),
            ],
          ),
        ],
      );
    } else if (step == 2) {
      final ready = o.status == 'ready';
      final ck = riderChecked(context).putIfAbsent(o.id, () => <int>{});
      final all = List.generate(o.items.length, (i) => i).every(ck.contains);
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header(
            ready ? 'Pick up the order' : 'Food is being cooked',
            ready ? 'Check every item before leaving' : 'The kitchen is finishing your order — hang tight',
          ),
          if (!ready) cashBox('🧑‍🍳 ${statusOf(o.status).label} · usually ready in 10–15 min', prepaid: true),
          const SizedBox(height: 12),
          for (var k = 0; k < o.items.length; k++)
            InkWell(
              onTap: ready
                  ? () {
                      // Ticks live in the partner app state so they survive live refreshes (S.checked); redraw this card.
                      setState(() => ck.contains(k) ? ck.remove(k) : ck.add(k));
                      HapticFeedback.selectionClick();
                    }
                  : null,
              child: Opacity(
                opacity: ready ? 1 : .55,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    border: k == o.items.length - 1 ? null : const Border(bottom: BorderSide(color: FP.line)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: ck.contains(k) ? FP.pine : Colors.white,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: ck.contains(k) ? FP.pine : FP.line, width: 2),
                        ),
                        child: ck.contains(k) ? const Icon(Icons.check, size: 15, color: Colors.white) : null,
                      ),
                      const SizedBox(width: 10),
                      VMark(o.items[k].diet),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(o.items[k].name, style: FP.bold),
                            Text('${o.items[k].portion} · ${sectionLabel(o.items[k].slot)}', style: FP.tiny),
                          ],
                        ),
                      ),
                      Text('× ${o.items[k].qty}', style: FP.bold),
                    ],
                  ),
                ),
              ),
            ),
          notes(false),
          const SizedBox(height: 14),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: ready && all && !_busy
                ? () async {
                    if (await _run(() => AppScope.rider(context).pickUp(o.id)) && context.mounted) toast(context, '🛵 Picked up — customer notified');
                  }
                : null,
            child: Text(ready ? (all ? 'Confirm pickup' : 'Tick all items to continue') : 'Waiting for kitchen…'),
          ),
        ],
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header('Deliver to customer', '${o.slot} · ${o.address.km} km'),
          const SizedBox(height: 14),
          Row(
            children: [
              Avatar(initial(o.customerName), bg: FP.mustard),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(o.customerName, style: FP.bold),
                    Text('For ${o.petSpecies == 'cat' ? '🐱' : '🐶'} ${o.petName ?? 'their pet'}', style: FP.small),
                  ],
                ),
              ),
              if (o.phone.isNotEmpty)
                IconButton.outlined(onPressed: () => launchUrl(Uri.parse('tel:${o.phone}')), icon: const Icon(Icons.phone_outlined), tooltip: 'Call customer'),
            ],
          ),
          RouteStops(stops: [(o.address.label, o.address.line, true)]),
          notes(true),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => launchUrl(mapsLink('${o.address.line}, ${db.settings.city}'), mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.navigation_outlined, size: 18),
            label: const Text('Navigate to drop'),
          ),
          o.cashOnDelivery ? cashBox('💵 Collect ${money(o.total)} in cash or UPI') : cashBox('✅ Prepaid via ${o.payment} — nothing to collect', prepaid: true),
          const Divider(),
          const Text('Enter the 4-digit OTP from the customer', style: FP.bold),
          const SizedBox(height: 10),
          // One numeric input drawn as 4 boxes: fast typing, paste and SMS autofill all land correctly.
          Semantics(
            container: true,
            label: 'Delivery OTP, 4 digits',
            child: SizedBox(
              height: 58,
              child: Stack(
                children: [
                  ListenableBuilder(
                    listenable: Listenable.merge([_otp, _focus]),
                    builder: (_, _) => Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < 4; i++)
                          Container(
                            width: 56,
                            height: 58,
                            margin: const EdgeInsets.symmetric(horizontal: 5),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: _focus.hasFocus && i == _otp.text.length.clamp(0, 3) ? FP.pine : FP.line,
                                width: _focus.hasFocus && i == _otp.text.length.clamp(0, 3) ? 2 : 1.5,
                              ),
                            ),
                            child: Text(i < _otp.text.length ? _otp.text[i] : '', style: FP.display(24)),
                          ),
                      ],
                    ),
                  ),
                  Positioned.fill(
                    child: Opacity(
                      opacity: 0,
                      alwaysIncludeSemantics: true, // screen readers (and focus on web) still see the OTP field
                      child: TextField(
                        controller: _otp,
                        focusNode: _focus,
                        keyboardType: TextInputType.number,
                        maxLength: 4,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        showCursor: false,
                        enableInteractiveSelection: false,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: const InputDecoration(counterText: '', semanticCounterText: '4-digit OTP'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: _busy ? null : _deliver,
            child: const Text('Mark as delivered'),
          ),
        ],
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Row(
            children: [
              for (var n = 1; n <= 3; n++)
                Expanded(
                  child: Container(
                    height: 5,
                    margin: EdgeInsets.only(right: n < 3 ? 6 : 0),
                    decoration: BoxDecoration(
                      color: n < step
                          ? FP.pine
                          : n == step
                          ? FP.mustard
                          : FP.line,
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: FpCard(padding: const EdgeInsets.all(18), child: body),
        ),
      ],
    );
  }
}
