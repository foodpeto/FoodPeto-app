// Small, forgiving JSON readers: the server sends plain JS objects, so numbers may be int or double
// and optional fields may be missing or null.
typedef Json = Map<String, dynamic>;

String jStr(Object? v, [String d = '']) => v == null ? d : '$v';
String? jStrN(Object? v) => v == null ? null : '$v';
int jInt(Object? v, [int d = 0]) => v is num ? v.round() : (v is String ? int.tryParse(v) ?? d : d);
int? jIntN(Object? v) => v is num ? v.round() : null;
double jDouble(Object? v, [double d = 0]) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) ?? d : d);
bool jBool(Object? v, [bool d = false]) => v is bool ? v : (v is num ? v != 0 : d);
Json jMap(Object? v) => v is Map ? v.cast<String, dynamic>() : <String, dynamic>{};
List<Json> jList(Object? v) => v is List ? v.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList() : const [];
List<String> jStrList(Object? v) => v is List ? v.where((e) => e != null).map((e) => '$e').toList() : const [];

/// Numbers that are whole are sent back as ints (so the server sees `3`, not `3.0`).
num jNum(double v) => v == v.roundToDouble() ? v.round() : v;
