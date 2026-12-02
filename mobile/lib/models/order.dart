// Orders as returned by /api/state (built by makeOrder in server/actions.js).
import '../core/logic.dart';
import 'json.dart';

class OrderItem implements PricedLine {
  const OrderItem({required this.recipeId, required this.name, required this.diet, required this.course, required this.price,
      required this.qty, required this.portion, required this.slot, required this.day});
  @override
  final String recipeId;
  @override
  final String? course;
  @override
  final int price;
  @override
  final int qty;
  final String name, diet, portion, slot, day;
  factory OrderItem.fromJson(Json j) => OrderItem(
        recipeId: jStr(j['recipeId']), name: jStr(j['name']), diet: jStr(j['diet']), course: jStrN(j['course']),
        price: jInt(j['price']), qty: jInt(j['qty'], 1), portion: jStr(j['portion']), slot: jStr(j['slot']), day: jStr(j['day']),
      );
}

/// "Before you order" notes for the kitchen.
class Instructions {
  const Instructions({this.comment = '', this.customization = const [], this.customText = '', this.request = '', this.allergies = const [], this.allergyText = ''});
  final String comment, customText, request, allergyText;
  final List<String> customization, allergies;
  factory Instructions.fromJson(Json j) => Instructions(
        comment: jStr(j['comment']), customization: jStrList(j['customization']), customText: jStr(j['customText']),
        request: jStr(j['request']), allergies: jStrList(j['allergies']), allergyText: jStr(j['allergyText']),
      );
}

class OrderAddress {
  const OrderAddress({required this.label, required this.line, required this.area, required this.km});
  final String label, line, area;
  final double km;
  factory OrderAddress.fromJson(Json j) => OrderAddress(label: jStr(j['label']), line: jStr(j['line']), area: jStr(j['area']), km: jDouble(j['km']));
}

class TimelineEntry {
  const TimelineEntry(this.status, this.at);
  final String status;
  final int at;
  factory TimelineEntry.fromJson(Json j) => TimelineEntry(jStr(j['s']), jInt(j['at']));
}

class Order {
  const Order({required this.id, required this.status, required this.createdAt, required this.address, required this.items, required this.slot,
      required this.payment, required this.total, required this.riderPay, required this.tip, required this.timeline, this.customerId,
      this.customerName = '', this.phone = '', this.petId, this.petName, this.petSpecies, this.petAllergies = const [],
      this.instructions = const Instructions(), this.subtotal = 0, this.delivery = 0, this.packing = 0, this.taxes = 0,
      this.discount = 0, this.freeMeal = 0, this.coupon, this.otp, this.riderId, this.arrivedAt, this.forDate, this.rating});
  final String id, status, slot, payment, customerName, phone;
  final String? customerId, petId, petName, petSpecies, coupon, otp, riderId;
  final int createdAt, total, riderPay, tip, subtotal, delivery, packing, taxes, discount, freeMeal;
  final int? arrivedAt, forDate, rating;
  final OrderAddress address;
  final List<OrderItem> items;
  final List<TimelineEntry> timeline;
  final List<String> petAllergies;
  final Instructions instructions;

  bool get isActive => status != 'delivered' && status != 'cancelled';
  int get itemCount => items.fold(0, (a, i) => a + i.qty);
  /// Partner earnings for this trip (web/rider/app.js pay()).
  int get pay => riderPay + tip;
  bool get cashOnDelivery => payment == 'Cash on delivery';
  /// When the order was delivered (or last changed) — web/rider/app.js last().
  int get lastAt => (timeline.where((t) => t.status == 'delivered').firstOrNull ?? (timeline.isEmpty ? TimelineEntry(status, createdAt) : timeline.last)).at;
  TimelineEntry? at(String s) => timeline.where((t) => t.status == s).firstOrNull;

  factory Order.fromJson(Json j) => Order(
        id: jStr(j['id']), status: jStr(j['status'], 'placed'), createdAt: jInt(j['createdAt']),
        address: OrderAddress.fromJson(jMap(j['address'])), items: jList(j['items']).map(OrderItem.fromJson).toList(),
        slot: jStr(j['slot']), payment: jStr(j['payment']), total: jInt(j['total']), riderPay: jInt(j['riderPay']), tip: jInt(j['tip']),
        timeline: jList(j['timeline']).map(TimelineEntry.fromJson).toList(), customerId: jStrN(j['customerId']),
        customerName: jStr(j['customerName']), phone: jStr(j['phone']), petId: jStrN(j['petId']), petName: jStrN(j['petName']),
        petSpecies: jStrN(j['petSpecies']), petAllergies: jStrList(j['petAllergies']), instructions: Instructions.fromJson(jMap(j['instructions'])),
        subtotal: jInt(j['subtotal']), delivery: jInt(j['delivery']), packing: jInt(j['packing']), taxes: jInt(j['taxes']),
        discount: jInt(j['discount']), freeMeal: jInt(j['freeMeal']), coupon: jStrN(j['coupon']), otp: jStrN(j['otp']),
        riderId: jStrN(j['riderId']), arrivedAt: jIntN(j['arrivedAt']), forDate: jIntN(j['forDate']), rating: jIntN(j['rating']),
      );
}
