// Constants mirrored 1:1 from web/shared/logic.js (DAYS, SLOTS, AREAS, PORTIONS, STATUS …).
// The server keeps its own copy (it requires logic.js); these are used for display and form options.

const kDays = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
const kDayNames = {
  'mon': 'Monday', 'tue': 'Tuesday', 'wed': 'Wednesday', 'thu': 'Thursday',
  'fri': 'Friday', 'sat': 'Saturday', 'sun': 'Sunday',
};
const kSlots = ['morning', 'evening'];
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
  const Portion(this.id, this.label, this.hint, this.mult);
  final String id, label, hint;
  final double mult;
}

const kPortions = [
  Portion('Small', 'Small · 250 g', 'Cats & pets under 10 kg', 1),
  Portion('Regular', 'Regular · 400 g', 'Pets 10–25 kg', 1.4),
  Portion('Large', 'Large · 600 g', 'Pets over 25 kg', 1.9),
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
  'Dairy': RegExp('paneer|curd|ghee|milk', caseSensitive: false),
  'Egg': RegExp('egg', caseSensitive: false),
  'Wheat': RegExp('wheat', caseSensitive: false),
  'Mutton': RegExp('mutton', caseSensitive: false),
  'Rice': RegExp('rice', caseSensitive: false),
  'Peas': RegExp('peas', caseSensitive: false),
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

/// Rider: seconds before an unanswered delivery request is declined (web/rider/app.js OFFER_SECONDS).
const kOfferSeconds = 30;
const kActiveStatuses = ['placed', 'cooking', 'ready', 'out'];
