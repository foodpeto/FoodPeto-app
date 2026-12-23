// Constants mirrored 1:1 from web/shared/logic.js (DAYS, SECTIONS, AREAS, PORTIONS, STATUS …).
// The server keeps its own copy (it requires logic.js); these are used for display and form options.

const kDays = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
const kDayNames = {
  'mon': 'Monday', 'tue': 'Tuesday', 'wed': 'Wednesday', 'thu': 'Thursday',
  'fri': 'Friday', 'sat': 'Saturday', 'sun': 'Sunday',
};

/// A section of the weekly menu. One bowl per section per day; ids match Recipe.diet.
class MenuSection {
  const MenuSection(this.id, this.label, this.emoji, this.sub);
  final String id, label, emoji, sub;
}

const kSections = [
  MenuSection('nonveg', 'Non-veg', '🍗', 'Chicken, mutton & fish'),
  MenuSection('egg', 'Egg meal', '🥚', 'Eggs are always fully cooked'),
  MenuSection('veg', 'Veg', '🥦', 'Paneer, dal & wholesome grains'),
];

/// Cats get their own weekly menu (Menu.catDays) with no veg section: cats are meat-eaters.
const kCatSections = [
  MenuSection('nonveg', 'Non-veg', '🍗', 'Chicken, mutton & fish, with very little grain'),
  MenuSection('egg', 'Egg meal', '🥚', 'Eggs are always fully cooked'),
];
const kCatMenuInfo = 'Cats are meat-eaters, so we do not offer veg bowls for cats. Their bowls have more protein and very little grain.';

/// The sections of the dog menu ('dog') or the cat menu ('cat').
List<MenuSection> sectionsFor(String species) => species == 'cat' ? kCatSections : kSections;

/// Label of a section / order-line slot ('nonveg' → 'Non-veg'); older orders keep their own text.
String sectionLabel(String id) => kSections.where((s) => s.id == id).firstOrNull?.label ?? id;

const kDeliverySlots = ['Morning · 8–10 AM', 'Lunch · 12–2 PM', 'Evening · 6–8 PM'];

class Area {
  const Area(this.name, this.km);
  final String name;
  final double km;
}

const kAreas = [
  Area('Malviya Nagar', 2.1), Area('C-Scheme', 4.6), Area('Vaishali Nagar', 7.8),
  Area('Mansarovar', 6.2), Area('Raja Park', 3.4), Area('Jagatpura', 5.5), Area('Bani Park', 6.9),
];

class Portion {
  const Portion(this.id, this.label, this.hint);
  final String id, label, hint;
}

const kPortions = [
  Portion('250 g', '250 g bowl', 'Cats & pets under 10 kg'),
  Portion('500 g', '500 g bowl', 'Pets 10 kg and above'),
];

const kCustomizations = ['Mashed / smooth texture', 'Chunky pieces', 'Boneless only', 'Extra protein', 'Less carbs', 'Grain-free', 'Less ghee / oil', 'Serve lukewarm'];
const kAllergens = ['Chicken', 'Fish', 'Dairy', 'Egg', 'Wheat', 'Mutton', 'Rice', 'Peas'];

enum Tone { info, mustard, sage, line, danger }

class OrderStatusInfo {
  const OrderStatusInfo(this.label, this.short, this.tone, this.icon, this.cust);
  final String label, short, icon, cust;
  final Tone tone;
}

const kStatus = {
  'placed': OrderStatusInfo('Order placed', 'New', Tone.info, '🧾', 'Waiting for the kitchen to confirm'),
  'cooking': OrderStatusInfo('Cooking fresh', 'Cooking', Tone.mustard, '🧑‍🍳', 'Our chefs are cooking your bowl right now'),
  'ready': OrderStatusInfo('Packed & ready', 'Ready', Tone.sage, '📦', 'Sealed fresh and waiting for pickup'),
  'out': OrderStatusInfo('Out for delivery', 'On the way', Tone.sage, '🛵', 'Your delivery partner is on the way'),
  'delivered': OrderStatusInfo('Delivered', 'Delivered', Tone.line, '✅', 'Delivered. Happy tail wags!'),
  'cancelled': OrderStatusInfo('Cancelled', 'Cancelled', Tone.danger, '✕', 'This order was cancelled'),
};
const kFlow = ['placed', 'cooking', 'ready', 'out', 'delivered'];

OrderStatusInfo statusOf(String status) => kStatus[status] ?? kStatus['placed']!;

/// Allergen detection used by the customer app (web/customer/app.js ALLERGEN_RX).
final kAllergenRx = {
  'Chicken': RegExp('chicken', caseSensitive: false),
  'Fish': RegExp('fish|tuna|salmon|sardine|rohu', caseSensitive: false),
  'Dairy': RegExp('paneer|curd|ghee|milk|lactose', caseSensitive: false),
  'Egg': RegExp('egg', caseSensitive: false),
  'Wheat': RegExp('wheat', caseSensitive: false),
  'Mutton': RegExp('mutton', caseSensitive: false),
  'Rice': RegExp('rice', caseSensitive: false),
  'Peas': RegExp(r'\bpeas?\b', caseSensitive: false),
};

const kPaymentMethods = [
  ('UPI', '📱', 'Google Pay, PhonePe, Paytm'),
  ('Card', '💳', 'Credit / debit card'),
  ('Cash on delivery', '💵', 'Pay cash or UPI at your door'),
];

const kVetModes = {'clinic': '🏥 At clinic', 'home': '🏠 Home visit', 'video': '📹 Video call'};
const kVetRequestStatus = {
  'new': ('Request sent', Tone.mustard),
  'contacted': ('Clinic contacted you', Tone.info),
  'booked': ('Appointment booked', Tone.sage),
  'closed': ('Closed', Tone.line),
};

const kServiceRequestStatus = {
  'new': ('Request sent', Tone.mustard),
  'contacted': ('They contacted you', Tone.info),
  'booked': ('Session booked', Tone.sage),
  'closed': ('Closed', Tone.line),
};

const kAccessoryRequestStatus = {
  'new': ('Request sent', Tone.mustard),
  'contacted': ('We contacted you', Tone.info),
  'booked': ('Order confirmed', Tone.sage),
  'closed': ('Closed', Tone.line),
};
const kAccessoryEmoji = {
  'Toys': '🧸', 'Grooming kits': '🧴', 'Customized nameplates': '🏷️', 'Pet beds': '🛏️', 'Collars & leashes': '🦮', 'Harnesses': '🎽', 'Bowls & feeders': '🥣',
  'Clothing & costumes': '👕', 'Carriers & crates': '🧳', 'Chews & bones': '🦴', 'Cat scratchers': '🐈', 'Litter & litter boxes': '🪣', 'Shampoo & care': '🧼', 'Training aids': '🎯',
};

/// Rider: seconds before an unanswered delivery request is declined (web/rider/app.js OFFER_SECONDS).
const kOfferSeconds = 30;
const kActiveStatuses = ['placed', 'cooking', 'ready', 'out'];
