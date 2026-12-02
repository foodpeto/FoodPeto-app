import 'package:flutter/material.dart';

import '../../common/widgets.dart';
import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/logic.dart';
import '../../core/theme.dart';
import '../../models/customer.dart';
import '../../routing/app_scope.dart';
import '../customer_app.dart';
import '../customer_controller.dart';
import '../customer_logic.dart';
import '../sheets/add_to_cart.dart';
import '../sheets/address_sheet.dart';
import '../widgets.dart';
import 'track_screen.dart';

/// Cart & checkout (#/cart) — Cart() and the place / coupon actions of web/customer/app.js.
class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final db = AppScope.of(context).db;
    final c = CustomerScope.of(context);
    final me = db.customers.first;
    final p = c.pet(me);
    final a = c.addr(me);
    final r = db.referral;

    if (c.cart.items.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cart', style: FP.bold)),
        body: EmptyState(
          emoji: '🥣',
          title: 'Your bowl is empty',
          text: 'Fresh meals for ${p?.name ?? 'your pet'} are a tap away.${r.available > 0 ? '\n\n🎁 You have ${r.available} free meal${r.available > 1 ? 's' : ''} to use' : ''}',
          action: FilledButton(onPressed: () => goTab(context, CustomerTab.menu), child: const Text("Browse this week's menu")),
        ),
      );
    }

    final hasMeal = c.cart.items.any((i) => i.course == 'meal');
    if (c.useFreeMeal && (r.available == 0 || !hasMeal)) c.useFreeMeal = false;
    final q = c.quoteFor(db, coupon: c.cart.coupon, freeMeal: c.useFreeMeal);
    c.deliverySlot ??= c.cart.items.any((i) => i.slot == 'morning') ? kDeliverySlots[0] : kDeliverySlots[2];
    final toFree = db.settings.freeAbove - q.subtotal;
    final cartDate = dateOf(c.cart.week!, c.cart.day!);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('FoodPeto Kitchen', style: FP.bold),
          Text('Delivering ${fmtDay(cartDate)} · ${a?.area ?? ''}', style: FP.tiny),
        ]),
      ),
      bottomNavigationBar: _CheckoutBar(total: q.total),
      body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        CSection(
          color: FP.sage,
          child: toFree > 0
              ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Add ${money(toFree)} more for FREE delivery 🛵', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: LinearProgressIndicator(value: (q.subtotal / (db.settings.freeAbove == 0 ? 1 : db.settings.freeAbove)).clamp(0, 1), minHeight: 6, color: FP.pine, backgroundColor: Colors.white),
                  ),
                ])
              : const Text('🎉 Yay! You get free delivery on this order', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        ),
        CSection(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final i in c.cart.items) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  VMark(i.diet),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(i.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text('${kSlotLabel[i.slot] ?? i.slot} · ${i.portion}', style: FP.tiny),
                    ]),
                  ),
                  QtyStepper(qty: i.qty, solid: true, onChange: (d) => c.bump(i.recipeId, i.slot, d)),
                  SizedBox(width: 66, child: Text(money(i.price * i.qty), textAlign: TextAlign.right, style: FP.bold)),
                ]),
              ),
              if (db.recipe(i.recipeId) case final rec?) ...[
                if (allergyHit(rec, p) case final hit?)
                  Padding(padding: const EdgeInsets.only(left: 24, bottom: 6), child: Text('⚠ Contains ${hit.toLowerCase()}', style: const TextStyle(color: FP.danger, fontWeight: FontWeight.w800, fontSize: 12.5))),
                if (p != null && !fitsPet(rec, p))
                  Padding(
                    padding: const EdgeInsets.only(left: 24, bottom: 6),
                    child: Text('✕ Not for ${p.name} — ${whyNot(rec, p)}. Remove it or switch pet.', style: const TextStyle(color: FP.danger, fontWeight: FontWeight.w800, fontSize: 12.5)),
                  ),
              ],
            ],
            const DashedLine(),
            Row(children: [
              TextButton(onPressed: () => goTab(context, CustomerTab.menu), child: const Text('+ Add more items')),
              const Spacer(),
              TextButton(
                onPressed: () {
                  c.clearCart();
                },
                child: const Text('Clear cart', style: TextStyle(color: FP.inkSoft)),
              ),
            ]),
          ]),
        ),
        CSection(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('COOKING FOR', style: TextStyle(fontWeight: FontWeight.w800, color: FP.inkSoft, fontSize: 12.5)),
            const SizedBox(height: 8),
            PetChips(pets: me.pets, selectedId: p?.id, onSelect: c.selectPet),
          ]),
        ),
        _Instructions(pet: p),
        if (r.available > 0)
          CSection(
            color: c.useFreeMeal ? FP.mustardSoft : null,
            onTap: hasMeal
                ? () {
                    c.useFreeMeal = !c.useFreeMeal;
                    c.changed();
                    if (c.useFreeMeal) toast(context, '🎁 Free meal applied');
                  }
                : null,
            child: Opacity(
              opacity: hasMeal ? 1 : .55,
              child: Row(children: [
                const Text('🎁', style: TextStyle(fontSize: 26)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Use a free meal', style: FP.bold),
                    Text(hasMeal ? 'You have ${r.available} from referrals · saves ${money(c.quoteFor(db, freeMeal: true).freeMeal)}' : 'Add a meal bowl to use it', style: FP.small),
                  ]),
                ),
                IgnorePointer(child: Switch(value: c.useFreeMeal, onChanged: hasMeal ? (_) {} : null)),
              ]),
            ),
          )
        else
          CSection(
            onTap: () => goTab(context, CustomerTab.refer),
            child: Row(children: [
              const Text('🎁', style: TextStyle(fontSize: 22)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Get a free meal', style: FP.bold),
                  Text('Invite ${r.per} friends · ${r.towardNext}/${r.per} done', style: FP.small),
                ]),
              ),
              const Icon(Icons.chevron_right),
            ]),
          ),
        CSection(
          onTap: () => _couponSheet(context),
          child: Row(children: [
            const Text('%', style: TextStyle(color: FP.mustard, fontSize: 22, fontWeight: FontWeight.w900)),
            const SizedBox(width: 12),
            Expanded(
              child: q.coupon != null
                  ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text("'${q.coupon}' applied", style: FP.bold),
                      Text('You saved ${money(q.discount)} 🎉', style: const TextStyle(color: FP.pine, fontWeight: FontWeight.w700, fontSize: 13)),
                    ])
                  : const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Apply coupon', style: FP.bold), Text('View all offers', style: FP.small)]),
            ),
            if (q.coupon != null) TextButton(onPressed: () => c.setCoupon(null), child: const Text('Remove')) else const Icon(Icons.chevron_right),
          ]),
        ),
        if (q.couponError != null && c.cart.coupon != null)
          Padding(padding: const EdgeInsets.fromLTRB(20, 6, 20, 0), child: Text(q.couponError!, style: const TextStyle(color: FP.danger, fontWeight: FontWeight.w700, fontSize: 13))),
        CSection(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('DELIVERY SLOT · ${fmtDay(cartDate).toUpperCase()}', style: const TextStyle(fontWeight: FontWeight.w800, color: FP.inkSoft, fontSize: 12.5)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final s in kDeliverySlots)
                FpChip(s, on: c.deliverySlot == s, onTap: () {
                  c.deliverySlot = s;
                  c.changed();
                }),
            ]),
            const Divider(),
            InkWell(
              onTap: () => showAddressSheet(context),
              child: Row(children: [
                const Icon(Icons.location_on_outlined, color: FP.mustard),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Deliver to ${a?.label ?? ''}', style: FP.bold),
                    Text('${a?.line ?? ''}, ${db.settings.city}', maxLines: 1, overflow: TextOverflow.ellipsis, style: FP.small),
                  ]),
                ),
                const Text('Change', style: TextStyle(color: FP.pine, fontWeight: FontWeight.w800, fontSize: 13)),
              ]),
            ),
          ]),
        ),
        CSection(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Bill details', style: FP.bold),
            const SizedBox(height: 6),
            Kv('Item total', money(q.subtotal)),
            Kv('Delivery fee · ${a?.km ?? ''} km', '',
                vWidget: q.delivery > 0
                    ? Text(money(q.delivery), textAlign: TextAlign.right)
                    : Text.rich(TextSpan(children: [
                        TextSpan(text: money(db.settings.deliveryFee), style: const TextStyle(decoration: TextDecoration.lineThrough, color: FP.inkFaint)),
                        const TextSpan(text: ' FREE', style: TextStyle(color: FP.pine, fontWeight: FontWeight.w800)),
                      ]))),
            Kv('Eco-friendly packing', money(q.packing)),
            Kv('GST (${db.settings.gstPct}%)', money(q.taxes)),
            if (q.freeMeal > 0) Kv('🎁 Free meal (referral reward)', '−${money(q.freeMeal)}', style: const TextStyle(color: FP.pine, fontWeight: FontWeight.w800)),
            if (q.discount > 0) Kv('Coupon ${q.coupon}', '−${money(q.discount)}', style: const TextStyle(color: FP.pine, fontWeight: FontWeight.w800)),
            const DashedLine(),
            Kv('To pay', money(q.total), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
          ]),
        ),
        CSection(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Pay with', style: FP.bold),
            for (final (v, e, d) in kPaymentMethods)
              InkWell(
                onTap: () {
                  c.payment = v;
                  c.changed();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(children: [
                    Text(e, style: const TextStyle(fontSize: 22)),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(v, style: FP.bold), Text(d, style: FP.tiny)])),
                    RadioDot(c.payment == v),
                  ]),
                ),
              ),
          ]),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(30, 10, 30, 0),
          child: Text('Review your order and address details to avoid cancellations. Orders can be cancelled until the kitchen starts cooking.',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: FP.inkFaint)),
        ),
      ]),
    );
  }
}

class _CheckoutBar extends StatelessWidget {
  const _CheckoutBar({required this.total});
  final int total;
  @override
  Widget build(BuildContext context) {
    final c = CustomerScope.of(context);
    return Material(
      color: Colors.white,
      elevation: 10,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(children: [
            Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(money(total), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
              const Text('Detailed bill above', style: TextStyle(fontSize: 11.5, color: FP.pine, fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(width: 14),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: c.busy ? null : () => _place(context),
                child: Text(c.busy ? 'Placing order…' : c.payment == 'Cash on delivery' ? 'Place order ›' : 'Pay ${money(total)} ›'),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Before-you-order instructions (Instructions()).
class _Instructions extends StatefulWidget {
  const _Instructions({required this.pet});
  final Pet? pet;
  @override
  State<_Instructions> createState() => _InstructionsState();
}

class _InstructionsState extends State<_Instructions> {
  late final CustomerController c = CustomerScope.read(context);
  late final _comment = TextEditingController(text: c.ins.comment);
  late final _custom = TextEditingController(text: c.ins.customText);
  late final _request = TextEditingController(text: c.ins.request);
  late final _allergy = TextEditingController(text: c.ins.allergyText);

  @override
  void dispose() {
    for (final x in [_comment, _custom, _request, _allergy]) {
      x.dispose();
    }
    super.dispose();
  }

  Widget _block(String title, List<Widget> children) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: FP.bold), const SizedBox(height: 8), ...children]),
      );

  @override
  Widget build(BuildContext context) {
    CustomerScope.of(context);
    final ins = c.ins;
    ins.allergies ??= [...?widget.pet?.allergies];
    final allergies = ins.allergies!;
    void tog(List<String> list, String v) {
      list.contains(v) ? list.remove(v) : list.add(v);
      c.changed();
    }

    return CSection(
      color: FP.creamSoft,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Eyebrow('Before you order'),
        const SizedBox(height: 2),
        Text("Tell the kitchen about ${widget.pet?.name ?? 'your pet'}'s bowl", style: FP.display(19)),
        _block('💬 Comment', [
          TextField(controller: _comment, minLines: 2, maxLines: 4, onChanged: (v) => ins.comment = v, decoration: InputDecoration(hintText: 'Anything we should know? e.g. ${widget.pet?.name ?? 'Bruno'} has been a bit fussy this week')),
        ]),
        _block('🎯 Customization', [
          Wrap(spacing: 8, runSpacing: 8, children: [for (final x in kCustomizations) FpChip(x, on: ins.customization.contains(x), onTap: () => tog(ins.customization, x))]),
          const SizedBox(height: 8),
          TextField(controller: _custom, onChanged: (v) => ins.customText = v, decoration: const InputDecoration(hintText: 'Other customization (e.g. no carrots, extra pumpkin)')),
        ]),
        _block('✨ Any special request', [
          TextField(controller: _request, minLines: 2, maxLines: 4, onChanged: (v) => ins.request = v, decoration: const InputDecoration(hintText: 'e.g. Pack treats separately, leave with the guard, birthday note 🎂')),
        ]),
        _block('⚠️ Any allergies', [
          Wrap(spacing: 8, runSpacing: 8, children: [for (final x in kAllergens) FpChip(x, danger: true, on: allergies.contains(x), onTap: () => tog(allergies, x))]),
          const SizedBox(height: 8),
          TextField(
            controller: _allergy,
            onChanged: (v) {
              ins.allergyText = v;
              c.changed();
            },
            decoration: const InputDecoration(hintText: 'Other allergies or medical conditions'),
          ),
          const SizedBox(height: 6),
          Text(allergies.isNotEmpty || ins.allergyText.isNotEmpty ? '✅ The kitchen checks every bowl against this list before packing.' : 'No allergies selected — tap any that apply.', style: FP.tiny),
        ]),
      ]),
    );
  }
}

Future<void> _couponSheet(BuildContext context) {
  final code = TextEditingController();
  return showFpSheet(context, (ctx, _) {
    final db = AppScope.read(ctx).db;
    final c = CustomerScope.read(context);
    final sub = c.quoteFor(db).subtotal;
    void apply(String raw) {
      final codeUp = raw.trim().toUpperCase();
      if (codeUp.isEmpty) return;
      final q = c.quoteFor(db, coupon: codeUp);
      if (q.couponError != null) return toast(ctx, q.couponError!);
      c.setCoupon(codeUp);
      Navigator.pop(ctx);
      toast(context, '🎉 $codeUp applied — you save ${money(q.discount)}');
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Offers for you', style: FP.display(20)),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: TextField(controller: code, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(hintText: 'Enter coupon code'))),
        const SizedBox(width: 8),
        FilledButton(onPressed: () => apply(code.text), child: const Text('Apply')),
      ]),
      const SizedBox(height: 12),
      for (final cp in db.coupons)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: FpCard(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                FpBadge('🏷 ${cp.code}', tone: Tone.mustard, fontSize: 13),
                const Spacer(),
                TextButton(onPressed: sub < cp.min ? null : () => apply(cp.code), child: const Text('APPLY')),
              ]),
              const SizedBox(height: 4),
              Text(cp.desc, style: const TextStyle(fontWeight: FontWeight.w700)),
              if (sub < cp.min) Text('Add ${money(cp.min - sub)} more to unlock', style: FP.tiny),
            ]),
          ),
        ),
    ]);
  });
}

/// Place order (A.place()): suitability check → test payment sheet for UPI/Card → placeOrder → "Order placed!".
Future<void> _place(BuildContext context) async {
  final repo = AppScope.read(context);
  final db = repo.db;
  final c = CustomerScope.read(context);
  final me = db.customers.first;
  final p = c.pet(me);
  final a = c.addr(me);
  final bad = c.cart.items.where((i) {
    final r = db.recipe(i.recipeId);
    return r != null && !fitsPet(r, p);
  }).firstOrNull;
  if (bad != null) return toast(context, "${bad.name} isn't suitable for ${p?.name} — remove it or switch pet", ms: 3500);
  // The checkout bar disappears when the cart is cleared, so keep the customer navigator for what follows.
  final navCtx = Navigator.of(context).context;

  Future<void> go() async {
    c.busy = true;
    c.changed();
    final res = await runAction(
      context,
      () => AppScope.customer(context).placeOrder(
        addressId: a!.id, petId: p!.id, week: c.cart.week!, day: c.cart.day!, slot: c.deliverySlot!, payment: c.payment, coupon: c.cart.coupon,
        useFreeMeal: c.useFreeMeal, items: [for (final i in c.cart.items) {'recipeId': i.recipeId, 'portion': i.portion, 'slot': i.slot, 'qty': i.qty}],
        instructions: c.ins.toJson(),
      ),
    );
    c.busy = false;
    c.changed();
    if (res == null || !navCtx.mounted) return;
    c.clearCart();
    final id = '${res['id']}';
    await showFpSheet(navCtx, (ctx, _) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(children: [
            const Text('🐾', style: TextStyle(fontSize: 72)),
            const SizedBox(height: 8),
            Text('Order placed!', style: FP.display(26)),
            const SizedBox(height: 6),
            Text('#$id · ${money(res['total'] as num)} · ${res['slot']}\nOur kitchen will start cooking shortly.', textAlign: TextAlign.center, style: FP.small),
            const SizedBox(height: 18),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.of(navCtx).pushReplacement(MaterialPageRoute(builder: (_) => TrackScreen(id: id)));
              },
              child: const Text('Track order'),
            ),
          ]),
        ));
  }

  if (c.payment == 'Cash on delivery') return go();
  final q = c.quoteFor(db, coupon: c.cart.coupon, freeMeal: c.useFreeMeal);
  final ok = await showFpSheet<bool>(context, (ctx, _) => Column(children: [
        const Eyebrow('Test payment · no money is charged'),
        const SizedBox(height: 8),
        Text(c.payment == 'UPI' ? 'Pay via UPI' : 'Pay by card', style: FP.display(22)),
        Text(money(q.total), style: FP.display(36, color: FP.pine)),
        const SizedBox(height: 8),
        const Text('A payment gateway (e.g. Razorpay) plugs in here.', style: FP.small),
        const SizedBox(height: 18),
        FilledButton(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)), onPressed: () => Navigator.pop(ctx, true), child: const Text('Simulate successful payment')),
        const SizedBox(height: 8),
        OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)), onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
      ]));
  if (ok == true && navCtx.mounted) await go();
}
