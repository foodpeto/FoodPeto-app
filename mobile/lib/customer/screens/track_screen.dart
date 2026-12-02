import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../common/widgets.dart';
import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/order.dart';
import '../../routing/app_scope.dart';

/// Order tracking (#/track/:id): route illustration, OTP, partner, timeline, rating, instructions, summary, cancel, WhatsApp help.
class TrackScreen extends StatelessWidget {
  const TrackScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    final db = AppScope.of(context).db;
    final o = db.order(id);
    if (o == null) {
      return Scaffold(appBar: AppBar(), body: EmptyState(emoji: '🧾', text: 'Order not found.', action: TextButton(onPressed: () => Navigator.maybePop(context), child: const Text('My orders'))));
    }
    final s = statusOf(o.status);
    final r = o.riderId == null ? null : db.rider(o.riderId!);
    final me = db.customers.first;
    final pet = me.pets.where((x) => x.id == o.petId).firstOrNull;
    final petName = pet?.name ?? o.petName ?? '';
    final petEmoji = (pet?.species ?? o.petSpecies) == 'cat' ? '🐱' : '🐶';
    final eta = const {'placed': '~45 min', 'cooking': '~35 min', 'ready': '~25 min', 'out': '~12 min'}[o.status];
    final phone = db.settings.phone;

    return Scaffold(
      body: ListView(padding: EdgeInsets.zero, children: [
        Container(
          padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 10, 16, 70),
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [FP.pine, FP.pineDeep])),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              InkWell(onTap: () => Navigator.maybePop(context), child: const Row(children: [Icon(Icons.chevron_left, color: FP.sageDeep), Text('Orders', style: TextStyle(color: FP.sageDeep, fontWeight: FontWeight.w700))])),
              const Spacer(),
              Text('#${o.id}', style: TextStyle(color: FP.creamSoft.withValues(alpha: .8), fontSize: 12)),
            ]),
            const SizedBox(height: 10),
            Text(o.status == 'cancelled' ? 'Order cancelled' : o.status == 'delivered' ? 'Delivered to ${petName.isEmpty ? 'your pet' : petName}! 🐾' : s.label, style: FP.display(26, color: FP.creamSoft)),
            const SizedBox(height: 4),
            Text(eta != null ? 'Arriving in $eta · ${o.slot}' : s.cust, style: TextStyle(color: FP.creamSoft.withValues(alpha: .85), fontWeight: FontWeight.w700)),
          ]),
        ),
        Transform.translate(
          offset: const Offset(0, -54),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ClipRRect(borderRadius: BorderRadius.circular(20), child: AspectRatio(aspectRatio: 440 / 190, child: _RouteMap(status: o.status))),
          ),
        ),
        Transform.translate(
          offset: const Offset(0, -54),
          child: Column(children: [
            if (o.isActive && o.otp != null)
              CSection(
                child: Row(children: [
                  const Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Share OTP at delivery', style: FP.bold),
                      Text('Only share once your order is in hand', style: FP.small),
                    ]),
                  ),
                  for (final d in o.otp!.split(''))
                    Container(
                      width: 34,
                      height: 40,
                      margin: const EdgeInsets.only(left: 6),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: FP.pine, borderRadius: BorderRadius.circular(9)),
                      child: Text(d, style: FP.display(20, color: Colors.white, weight: FontWeight.w700)),
                    ),
                ]),
              ),
            if (r != null)
              CSection(
                child: Row(children: [
                  Avatar(initial(r.name), bg: FP.mustard),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r.name, style: FP.bold),
                      Text('★ ${r.rating} · ${r.vehicle.split(' · ').first}', style: FP.small),
                      Text(o.status == 'out' ? 'On the way to you' : o.status == 'delivered' ? 'Delivered your order' : 'Assigned · will pick up when packed', style: FP.tiny),
                    ]),
                  ),
                  IconButton.outlined(onPressed: () => launchUrl(Uri.parse('tel:${r.phone}')), icon: const Icon(Icons.phone_outlined), tooltip: 'Call'),
                ]),
              )
            else if (o.isActive)
              const CSection(
                child: Row(children: [
                  Text('🛵', style: TextStyle(fontSize: 24)),
                  SizedBox(width: 12),
                  Expanded(child: Text("We'll assign a delivery partner as soon as your food is nearly ready.", style: FP.small)),
                ]),
              ),
            if (o.status != 'cancelled') CSection(child: _Timeline(o: o, riderFirstName: r?.name.split(' ').first)),
            if (o.status == 'delivered' && o.rating == null)
              CSection(
                child: Column(children: [
                  Text('How did ${petName.isEmpty ? 'your pet' : petName} like it?', style: FP.bold),
                  const SizedBox(height: 6),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (var n = 1; n <= 5; n++)
                      IconButton(onPressed: () => _rate(context, o.id, n), icon: const Icon(Icons.star_rounded, size: 34, color: FP.line), tooltip: '$n stars'),
                  ]),
                ]),
              )
            else if (o.rating != null)
              CSection(child: Row(children: [const Text('You rated', style: FP.bold), const Spacer(), Text(stars(o.rating!), style: const TextStyle(color: FP.mustard, fontSize: 16))])),
            _InsSummary(o.instructions),
            CSection(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [const Text('Order summary', style: FP.bold), const Spacer(), Text(fmtDay(o.forDate ?? o.createdAt), style: FP.small)]),
                const SizedBox(height: 2),
                Text('For $petEmoji $petName · ${o.address.label} · ${o.payment}', style: FP.small),
                const SizedBox(height: 8),
                for (final i in o.items)
                  Kv('', money(i.price * i.qty),
                      kWidget: Row(children: [
                        VMark(i.diet),
                        const SizedBox(width: 6),
                        Flexible(child: Text('${i.name} × ${i.qty} ')),
                        Text(i.portion, style: const TextStyle(fontSize: 11.5, color: FP.inkFaint)),
                      ])),
                if (o.freeMeal > 0) Kv('🎁 Free meal', '−${money(o.freeMeal)}', style: const TextStyle(color: FP.pine, fontWeight: FontWeight.w800)),
                if (o.discount > 0) Kv('Coupon ${o.coupon ?? ''}', '−${money(o.discount)}', style: const TextStyle(color: FP.pine, fontWeight: FontWeight.w800)),
                const DashedLine(),
                Kv('Total ${o.cashOnDelivery ? 'to pay' : 'paid'}', money(o.total), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (o.status == 'placed')
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: FP.danger),
                    onPressed: () async {
                      if (!await confirmDialog(context, 'Cancel this order?', yes: 'Cancel order', no: 'Keep it')) return;
                      if (!context.mounted) return;
                      final ok = await runAction(context, () async {
                        await AppScope.customer(context).cancelOrder(o.id);
                        return true;
                      });
                      if (ok == true && context.mounted) toast(context, 'Order cancelled. Refund initiated.');
                    },
                    child: const Text('Cancel order'),
                  ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: FP.whatsapp),
                  onPressed: () => launchUrl(Uri.parse('https://wa.me/91$phone?text=${Uri.encodeComponent('Hi FoodPeto, I need help with order #${o.id}')}'), mode: LaunchMode.externalApplication),
                  icon: const Icon(Icons.chat_outlined),
                  label: const Text('Chat with us on WhatsApp'),
                ),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 40),
      ]),
    );
  }

  Future<void> _rate(BuildContext context, String id, int n) {
    final text = TextEditingController();
    return showFpSheet(context, (ctx, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Thanks for rating!', textAlign: TextAlign.center, style: FP.display(20)),
          const SizedBox(height: 8),
          Text(stars(n), textAlign: TextAlign.center, style: const TextStyle(color: FP.mustard, fontSize: 32)),
          const SizedBox(height: 8),
          TextField(controller: text, minLines: 2, maxLines: 4, decoration: const InputDecoration(hintText: 'Tell us what your pet thought (optional)')),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () async {
              final ok = await runAction(ctx, () async {
                await AppScope.customer(ctx).rateOrder(id, n, text.text);
                return true;
              });
              if (ok == true && ctx.mounted) {
                Navigator.pop(ctx);
                toast(context, 'Thank you! 🐾');
              }
            },
            child: const Text('Submit'),
          ),
        ]));
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.o, this.riderFirstName});
  final Order o;
  final String? riderFirstName;
  @override
  Widget build(BuildContext context) {
    final i = kFlow.indexOf(o.status);
    return Column(children: [
      for (var k = 0; k < kFlow.length; k++)
        Builder(builder: (_) {
          final key = kFlow[k];
          final t = o.at(key);
          final done = k < i || o.status == 'delivered';
          final now = key == o.status && o.status != 'delivered';
          final last = k == kFlow.length - 1;
          final sub = t != null ? fmtTime(t.at) : (key == 'out' && riderFirstName != null && o.status != 'out' ? '$riderFirstName is heading to the kitchen' : '');
          return IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Column(children: [
                Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: done ? FP.pine : now ? FP.mustard : FP.line),
                  child: done ? const Icon(Icons.check, size: 14, color: Colors.white) : null,
                ),
                if (!last) Expanded(child: Container(width: 2, color: done ? FP.pine : FP.line)),
              ]),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: last ? 0 : 18),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(statusOf(key).label, style: TextStyle(fontWeight: FontWeight.w800, color: done || now ? FP.ink : FP.inkFaint)),
                    if (sub.isNotEmpty) Text(sub, style: FP.small),
                  ]),
                ),
              ),
            ]),
          );
        }),
    ]);
  }
}

class _InsSummary extends StatelessWidget {
  const _InsSummary(this.ins);
  final Instructions ins;
  @override
  Widget build(BuildContext context) {
    final rows = [
      ('💬 Comment', ins.comment),
      ('🎯 Customization', [...ins.customization, ins.customText].where((x) => x.isNotEmpty).join(', ')),
      ('✨ Special request', ins.request),
      ('⚠️ Allergies', [...ins.allergies, ins.allergyText].where((x) => x.isNotEmpty).join(', ')),
    ].where((r) => r.$2.isNotEmpty).toList();
    if (rows.isEmpty) return const SizedBox.shrink();
    return CSection(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Your instructions', style: FP.bold),
        for (final (k, v) in rows) Kv(k, v, kWidget: Text(k, style: const TextStyle(color: FP.inkSoft))),
      ]),
    );
  }
}

/// Illustrated kitchen → home route with the scooter moving while the order is out (mapSvg()).
class _RouteMap extends StatefulWidget {
  const _RouteMap({required this.status});
  final String status;
  @override
  State<_RouteMap> createState() => _RouteMapState();
}

class _RouteMapState extends State<_RouteMap> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(seconds: 14));

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_RouteMap old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.status == 'out') {
      if (!_a.isAnimating) _a.repeat();
    } else {
      _a.stop();
    }
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        final k = box.maxWidth / 440;
        final path = _routePath(k);
        final metric = path.computeMetrics().first;
        Widget marker(Offset c, String e, Color border, {double r = 20, Color fill = Colors.white}) => Positioned(
              left: c.dx - r * k,
              top: c.dy - r * k,
              child: Container(
                width: r * 2 * k,
                height: r * 2 * k,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: fill, shape: BoxShape.circle, border: Border.all(color: border, width: 3 * k)),
                child: Text(e, style: TextStyle(fontSize: r * k)),
              ),
            );
        return Stack(children: [
          Positioned.fill(child: CustomPaint(painter: _MapPainter(k, path))),
          marker(Offset(60 * k, 130 * k), '🧑‍🍳', FP.pine),
          marker(Offset(380 * k, 70 * k), '🏠', FP.mustard),
          if (widget.status == 'delivered')
            Positioned(
              left: (350 - 14) * k,
              top: (48 - 14) * k,
              child: Container(width: 28 * k, height: 28 * k, alignment: Alignment.center, decoration: const BoxDecoration(color: FP.pine, shape: BoxShape.circle), child: Text('✓', style: TextStyle(color: Colors.white, fontSize: 14 * k))),
            ),
          if (widget.status == 'out')
            AnimatedBuilder(
              animation: _a,
              builder: (_, _) {
                final pos = metric.getTangentForOffset(metric.length * .95 * _a.value)!.position;
                return Positioned(
                  left: pos.dx - 17 * k,
                  top: pos.dy - 17 * k,
                  child: Container(width: 34 * k, height: 34 * k, alignment: Alignment.center, decoration: const BoxDecoration(color: FP.mustard, shape: BoxShape.circle), child: Text('🛵', style: TextStyle(fontSize: 17 * k))),
                );
              },
            ),
        ]);
      });

  // M60,130 C120,40 200,170 260,90 S360,40 380,70
  static Path _routePath(double k) => Path()
    ..moveTo(60 * k, 130 * k)
    ..cubicTo(120 * k, 40 * k, 200 * k, 170 * k, 260 * k, 90 * k)
    ..cubicTo(320 * k, 10 * k, 360 * k, 40 * k, 380 * k, 70 * k);
}

class _MapPainter extends CustomPainter {
  _MapPainter(this.k, this.route);
  final double k;
  final Path route;
  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFFEFEBD8));
    final road = Paint()
      ..color = const Color(0xFFE2DCC0)
      ..strokeWidth = 14 * k
      ..style = PaintingStyle.stroke;
    c.drawLine(Offset(0, 60 * k), Offset(s.width, 60 * k), road);
    c.drawLine(Offset(0, 150 * k), Offset(s.width, 150 * k), road);
    c.drawLine(Offset(150 * k, 0), Offset(150 * k, s.height), road);
    c.drawLine(Offset(320 * k, 0), Offset(320 * k, s.height), road);
    final block = Paint()..color = FP.sageDeep;
    for (final r in [const Rect.fromLTWH(170, 78, 60, 50), const Rect.fromLTWH(20, 10, 80, 34), const Rect.fromLTWH(340, 110, 80, 30)]) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(r.left * k, r.top * k, r.width * k, r.height * k), Radius.circular(8 * k)), block);
    }
    final dash = Paint()
      ..color = FP.pine
      ..strokeWidth = 4 * k
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final m in route.computeMetrics()) {
      for (double d = 0; d < m.length; d += 15 * k) {
        c.drawPath(m.extractPath(d, d + 8 * k), dash);
      }
    }
  }

  @override
  bool shouldRepaint(_MapPainter o) => o.k != k;
}
