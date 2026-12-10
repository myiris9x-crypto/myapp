/// Money is stored as whole paise and quantities as whole thousandths, so
/// totals never pick up floating-point rounding errors.
library;

/// Parses user input such as "1,250.50" or "१२५०" into an integer scaled by
/// 10^[decimals]. Returns null when the text is not a valid positive number.
int? parseScaled(String text, int decimals) {
  final buf = StringBuffer();
  for (final r in text.runes) {
    if (r >= 0x966 && r <= 0x96F) {
      buf.writeCharCode(r - 0x966 + 0x30);
    } else {
      buf.writeCharCode(r);
    }
  }
  final s = buf.toString().replaceAll(RegExp(r'[,\s₹]'), '');
  final m = RegExp(r'^(\d{0,10})(?:\.(\d*))?$').firstMatch(s);
  if (m == null) return null;
  final whole = m[1]!, frac = m[2] ?? '';
  if (whole.isEmpty && frac.isEmpty) return null;
  if (frac.length > decimals) return null;
  return int.parse('${whole.isEmpty ? '0' : whole}${frac.padRight(decimals, '0')}');
}

int? parseMoney(String t) => parseScaled(t, 2);
int? parseQty(String t) => parseScaled(t, 3);

/// Indian digit grouping: 1234567 -> 12,34,567
String groupIndian(int n) {
  final s = n.toString();
  if (s.length <= 3) return s;
  var head = s.substring(0, s.length - 3);
  final parts = <String>[];
  while (head.length > 2) {
    parts.insert(0, head.substring(head.length - 2));
    head = head.substring(0, head.length - 2);
  }
  if (head.isNotEmpty) parts.insert(0, head);
  return '${parts.join(',')},${s.substring(s.length - 3)}';
}

/// 3800000 paise -> "₹38,000". Paise are shown only when there are any.
String rupees(int paise) {
  final neg = paise < 0, a = paise.abs(), p = a % 100;
  return '${neg ? '−' : ''}₹${groupIndian(a ~/ 100)}${p == 0 ? '' : '.${p.toString().padLeft(2, '0')}'}';
}

/// Short form for chart axes: ₹950, ₹12K, ₹1.5L, ₹2.3Cr
String rupeesShort(int paise) {
  final r = paise / 100;
  String f(double v, String u) {
    final t = v.toStringAsFixed(v >= 100 ? 0 : 1);
    return '₹${t.endsWith('.0') ? t.substring(0, t.length - 2) : t}$u';
  }

  if (r >= 9995000) return f(r / 10000000, 'Cr');
  if (r >= 99950) return f(r / 100000, 'L');
  if (r >= 1000) return f(r / 1000, 'K');
  return '₹${r.round()}';
}

/// 2500 -> "2.5", 100000 -> "100"
String qtyText(int milli) => _plain(milli, 3);

/// Paise as plain editable text: 38050 -> "380.5"
String moneyInput(int paise) => _plain(paise, 2);

String _plain(int v, int decimals) {
  var scale = 1;
  for (var i = 0; i < decimals; i++) {
    scale *= 10;
  }
  final f = (v % scale).toString().padLeft(decimals, '0').replaceFirst(RegExp(r'0+$'), '');
  return f.isEmpty ? '${v ~/ scale}' : '${v ~/ scale}.$f';
}

/// quantity (thousandths) x rate (paise), rounded to the nearest paisa.
int mulMilli(int milli, int paise) =>
    ((BigInt.from(milli) * BigInt.from(paise) + BigInt.from(500)) ~/ BigInt.from(1000)).toInt();

int materialTotal({required int qtyMilli, required int ratePaise}) => mulMilli(qtyMilli, ratePaise);

int labourTotal({required int workers, required int wagePaise, required int daysMilli}) =>
    mulMilli(daysMilli * workers, wagePaise);
