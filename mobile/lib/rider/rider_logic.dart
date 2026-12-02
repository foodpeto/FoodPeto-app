// Partner-side helpers translated from web/rider/app.js (me, myActive, myDone, offers, todayStats, mapsLink).
import '../core/constants.dart';
import '../core/format.dart';
import '../models/order.dart';
import '../models/snapshot.dart';

Rider? riderMe(Snapshot db) {
  final id = db.session?.riderId;
  return id == null ? null : db.rider(id);
}

String kitchenName(Snapshot db) => db.settings.kitchen.isEmpty ? 'FoodPeto Kitchen · Jaipur' : db.settings.kitchen;

Order? myActive(Snapshot db, String myId) => db.orders.where((o) => o.riderId == myId && kActiveStatuses.contains(o.status)).firstOrNull;

List<Order> myDone(Snapshot db, String myId) =>
    db.orders.where((o) => o.riderId == myId && o.status == 'delivered').toList()..sort((a, b) => b.lastAt.compareTo(a.lastAt));

/// Open requests: unassigned orders being cooked or packed, oldest first (the server already hides ones this partner declined).
List<Order> offers(Snapshot db) =>
    db.orders.where((o) => o.riderId == null && ['cooking', 'ready'].contains(o.status)).toList()..sort((a, b) => a.createdAt.compareTo(b.createdAt));

({int trips, int earned}) todayStats(Snapshot db, String myId) {
  final now = DateTime.now().millisecondsSinceEpoch;
  final list = myDone(db, myId).where((o) => sameDay(o.lastAt, now)).toList();
  return (trips: list.length, earned: list.fold(0, (a, o) => a + o.pay));
}

Uri mapsLink(String q) => Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(q)}');

/// Notes for the partner/kitchen (insNotes()). forRider hides allergies & customisation (kitchen concerns).
List<(String text, bool danger)> insNotes(Order o, {required bool forRider}) {
  final i = o.instructions;
  final out = <(String, bool)>[];
  final allergies = {...i.allergies, ...o.petAllergies}.toList();
  if (!forRider) {
    if (allergies.isNotEmpty || i.allergyText.isNotEmpty) out.add(('⚠ Allergies: ${[...allergies, i.allergyText].where((x) => x.isNotEmpty).join(', ')}', true));
    if (i.customization.isNotEmpty || i.customText.isNotEmpty) out.add(('🎯 ${[...i.customization, i.customText].where((x) => x.isNotEmpty).join(', ')}', false));
  }
  if (i.request.isNotEmpty) out.add(('✨ ${i.request}', false));
  if (i.comment.isNotEmpty) out.add(('💬 ${i.comment}', false));
  return out;
}
