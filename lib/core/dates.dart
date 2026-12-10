const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime today() => dayOf(DateTime.now());
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);
DateTime weekStart(DateTime d) => addDays(d, 1 - d.weekday);
DateTime monthStart(DateTime d) => DateTime(d.year, d.month);

String _2(int n) => n.toString().padLeft(2, '0');
String dateKey(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${_2(d.month)}-${_2(d.day)}';

DateTime? tryParseKey(Object? s) {
  if (s is! String) return null;
  final m = RegExp(r'^(\d{4})-(\d\d)-(\d\d)$').firstMatch(s);
  if (m == null) return null;
  final d = DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  return dateKey(d) == s ? d : null;
}

String dayLabel(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';
String shortDay(DateTime d) => '${d.day} ${_months[d.month - 1]}';
String weekday(DateTime d) => _days[d.weekday - 1];
String monthShort(DateTime d) => _months[d.month - 1];
String monthLabel(DateTime d) => '${_months[d.month - 1]} ${d.year}';

/// "Today", "Yesterday" or "Mon, 8 Dec 2026"
String friendlyDay(DateTime d) {
  final t = today();
  if (d == t) return 'Today, ${shortDay(d)}';
  if (d == addDays(t, -1)) return 'Yesterday, ${shortDay(d)}';
  return '${weekday(d)}, ${dayLabel(d)}';
}

/// Inclusive range of days. Null ends are open.
class Span {
  const Span(this.from, this.to, this.label);
  final DateTime? from, to;
  final String label;

  static const all = Span(null, null, 'All time');
  static Span day(DateTime d) => Span(d, d, friendlyDay(d));
  static Span week(DateTime d) => Span(weekStart(d), addDays(weekStart(d), 6), 'This week');
  static Span month(DateTime d) => Span(monthStart(d), DateTime(d.year, d.month + 1, 0), 'This month');
  static Span lastMonth(DateTime d) => Span(DateTime(d.year, d.month - 1), DateTime(d.year, d.month, 0), 'Last month');
  static Span custom(DateTime a, DateTime b) => Span(a, b, '${dayLabel(a)} to ${dayLabel(b)}');

  bool has(DateTime d) => (from == null || !d.isBefore(from!)) && (to == null || !d.isAfter(to!));
  bool get isAll => from == null && to == null;
}
