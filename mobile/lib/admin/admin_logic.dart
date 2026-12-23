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
/// day → section (nonveg / egg / veg) → recipe id: the editable copy of a week's menu (S.draft).
typedef MenuDraft = Map<String, Map<String, String?>>;

/// species 'dog' = the main menu (non-veg / egg / veg); 'cat' = the cat menu (non-veg / egg).
MenuDraft emptyDraft([String species = 'dog']) => {
      for (final d in kDays) d: {for (final s in sectionsFor(species)) s.id: null}
    };

MenuDraft draftOf(Menu? m, [String species = 'dog']) => {
      for (final d in kDays) d: {for (final s in sectionsFor(species)) s.id: m?.dish(d, s.id, species)}
    };

/// One bowl per section per day.
int menuSize([String species = 'dog']) => kDays.length * sectionsFor(species).length;

int filledSlots(MenuDraft d) => kDays.fold(0, (a, day) => a + d[day]!.values.where((v) => v != null).length);

bool draftComplete(MenuDraft d, [String species = 'dog']) => filledSlots(d) == menuSize(species);

/// Payload for saveMenu (same shape as the web draft): the dog menu plus the cat menu under `cats`.
Map<String, Object?> menuPayload(MenuDraft d, String note, MenuDraft cats, String catNote) => {
      'days': d, 'note': note, 'cats': {'days': cats, 'note': catNote},
    };

/// Meals that may go on the dog or the cat menu.
bool forSpecies(Recipe r, String species) => r.species.contains(species);

/// "Auto-fill & rotate" (A.shuffle): fills every section with a rotation of available meals, seeded by week number.
/// Returns null when a section has no meals.
MenuDraft? rotationDraft(List<Recipe> recipes, String week, [String species = 'dog']) {
  final meals = recipes.where((r) => r.course == 'meal' && r.available && forSpecies(r, species)).toList();
  final by = {for (final s in sectionsFor(species)) s.id: meals.where((r) => r.diet == s.id).toList()};
  if (by.values.any((l) => l.isEmpty)) return null;
  final seed = int.parse(week.split('W')[1]);
  final d = emptyDraft(species);
  for (var i = 0; i < kDays.length; i++) {
    by.forEach((section, list) => d[kDays[i]]![section] = list[(i + seed) % list.length].id);
  }
  return d;
}

bool isPastWeek(String week) => weekStart(week).isBefore(weekStart(weekKey()));
