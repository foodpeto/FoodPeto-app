// Staff-side helpers translated from web/admin/app.js (live, petLabel, insBlock, role permissions, menu draft).
import '../core/constants.dart';
import '../core/format.dart';
import '../core/logic.dart';
import '../models/catalog.dart';
import '../models/order.dart';
import '../models/snapshot.dart';

/// Orders still in progress (live()).
List<Order> liveOrders(Snapshot db) => db.orders.where((o) => o.status != 'delivered' && o.status != 'cancelled').toList();

bool isToday(int t) => sameDay(t, DateTime.now().millisecondsSinceEpoch);

String petLabel(Order o) => o.petName == null || o.petName!.isEmpty ? '' : '${o.petSpecies == 'cat' ? '🐱' : '🐶'} ${o.petName}';

/// The board's columns (Orders() lanes): status, label, emoji.
const kLanes = [
  ('placed', 'New', '🧾'),
  ('cooking', 'Cooking', '🧑‍🍳'),
  ('ready', 'Ready for pickup', '📦'),
  ('out', 'Out for delivery', '🛵'),
  ('delivered', 'Delivered today', '✅'),
];

/// Orders in one lane, sorted like the web board (delivered: newest first; others: oldest first).
List<Order> laneOrders(Snapshot db, String status) {
  final list = db.orders.where((o) => o.status == status && (status != 'delivered' || isToday(o.lastAt))).toList();
  list.sort((a, b) => status == 'delivered' ? b.createdAt.compareTo(a.createdAt) : a.createdAt.compareTo(b.createdAt));
  return list;
}

/// Kitchen notes on an order card (insBlock()): allergies (shown in red), customisation, special request, comment.
List<(String text, bool danger)> kitchenNotes(Order o) {
  final i = o.instructions;
  final out = <(String, bool)>[];
  final allergies = {...i.allergies, ...o.petAllergies}.toList();
  if (allergies.isNotEmpty || i.allergyText.isNotEmpty) out.add(('⚠ Allergies: ${[...allergies, i.allergyText].where((x) => x.isNotEmpty).join(', ')}', true));
  if (i.customization.isNotEmpty || i.customText.isNotEmpty) out.add(('🎯 ${[...i.customization, i.customText].where((x) => x.isNotEmpty).join(' · ')}', false));
  if (i.request.isNotEmpty) out.add(('✨ ${i.request}', false));
  if (i.comment.isNotEmpty) out.add(('💬 ${i.comment}', false));
  return out;
}

/// The partner's other in-progress order, if any (busy in the assign list).
bool riderBusy(Snapshot db, String riderId, {String? exceptOrder}) =>
    db.orders.any((x) => x.riderId == riderId && x.id != exceptOrder && kActiveStatuses.contains(x.status));

// ---------------- staff roles ----------------
/// owner / manager / kitchen (myRole()).
String staffRole(Snapshot db) => db.session?.staffRole ?? 'kitchen';
/// Owners and managers approve partners, add them and reset passwords (isManager()).
bool isManager(Snapshot db) => const ['owner', 'manager'].contains(staffRole(db));

// ---------------- weekly menu draft ----------------
/// day → slot → {nonveg, veg}: the editable copy of a week's menu (S.draft).
typedef MenuDraft = Map<String, Map<String, Map<String, String?>>>;

MenuDraft emptyDraft() => {
      for (final d in kDays) d: {for (final s in kSlots) s: {'nonveg': null, 'veg': null}}
    };

MenuDraft draftOf(Menu? m) {
  final d = emptyDraft();
  if (m == null) return d;
  for (final day in kDays) {
    for (final s in kSlots) {
      final x = m.slot(day, s);
      d[day]![s] = {'nonveg': x.nonveg, 'veg': x.veg};
    }
  }
  return d;
}

MenuDraft copyDraft(MenuDraft d) => {
      for (final e in d.entries) e.key: {for (final s in e.value.entries) s.key: Map.of(s.value)}
    };

int filledSlots(MenuDraft d) => kDays.fold(0, (a, day) => a + kSlots.fold(0, (b, s) => b + d[day]![s]!.values.where((v) => v != null).length));

bool draftComplete(MenuDraft d) => filledSlots(d) == kDays.length * kSlots.length * 2;

/// Payload for saveMenu (same shape as the web draft).
Map<String, Object?> menuPayload(MenuDraft d, String note) => {'days': d, 'note': note};

/// A dish fits a column: veg column → veg & egg bowls, non-veg column → non-veg (fitsSlot()).
bool fitsSlot(Recipe r, String col) => col == 'veg' ? r.diet != 'nonveg' : r.diet == 'nonveg';

/// "Auto-fill & rotate" (A.shuffle): fills every slot with a rotation of available meals, seeded by week number.
/// Returns null when there aren't both veg and non-veg meals.
MenuDraft? rotationDraft(List<Recipe> recipes, String week) {
  final meals = recipes.where((r) => r.course == 'meal' && r.available).toList();
  final nv = meals.where((r) => r.diet == 'nonveg').toList();
  final v = meals.where((r) => r.diet != 'nonveg').toList();
  if (nv.isEmpty || v.isEmpty) return null;
  final seed = int.parse(week.split('W')[1]);
  final d = emptyDraft();
  for (var i = 0; i < kDays.length; i++) {
    final day = kDays[i];
    d[day]!['morning'] = {'nonveg': nv[(i * 2 + seed) % nv.length].id, 'veg': v[(i * 2 + seed) % v.length].id};
    d[day]!['evening'] = {'nonveg': nv[(i * 2 + 1 + seed) % nv.length].id, 'veg': v[(i * 2 + 1 + seed) % v.length].id};
  }
  return d;
}

bool isPastWeek(String week) => weekStart(week).isBefore(weekStart(weekKey()));
