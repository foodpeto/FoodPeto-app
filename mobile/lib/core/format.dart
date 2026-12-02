// Formatting helpers matching web/shared/ui.js (money, fmtTime, fmtDate, fmtDay, timeAgo, stars).
// Dates are shown the way the web apps show them with the 'en-IN' locale.
import 'logic.dart';

const _wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sept', 'Oct', 'Nov', 'Dec'];

DateTime _dt(Object t) => t is DateTime ? t : DateTime.fromMillisecondsSinceEpoch((t as num).toInt());

/// '₹' + Math.round(n).toLocaleString('en-IN')  → ₹1,23,456
String money(num n) {
  final v = jsRound(n);
  final neg = v < 0;
  final s = v.abs().toString();
  String out;
  if (s.length <= 3) {
    out = s;
  } else {
    final last3 = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    out = '${parts.join(',')},$last3';
  }
  return '₹${neg ? '-' : ''}$out';
}

/// "12:21 pm"
String fmtTime(Object t) {
  final d = _dt(t);
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'am' : 'pm'}';
}

/// "12 Nov"
String fmtDate(Object t) {
  final d = _dt(t);
  return '${d.day} ${_mo[d.month - 1]}';
}

/// "Thu, 12 Nov"
String fmtDay(Object t) {
  final d = _dt(t);
  return '${_wd[d.weekday - 1]}, ${d.day} ${_mo[d.month - 1]}';
}

/// Two-letter weekday ("Mo") as used by the partner earnings chart.
String weekdayShort2(DateTime d) => _wd[d.weekday - 1].substring(0, 2);

String timeAgo(num t) {
  final s = ((DateTime.now().millisecondsSinceEpoch - t) / 1000).round();
  if (s < 60) return 'just now';
  final m = (s / 60).round();
  if (m < 60) return '$m min ago';
  final h = (m / 60).round();
  if (h < 24) return '$h hr ago';
  final d = (h / 24).round();
  return d == 1 ? 'yesterday' : '$d days ago';
}

String stars(num n) {
  final r = jsRound(n).clamp(0, 5);
  return '★' * r + '☆' * (5 - r);
}

bool sameDay(Object a, Object b) {
  final x = _dt(a), y = _dt(b);
  return x.year == y.year && x.month == y.month && x.day == y.day;
}
