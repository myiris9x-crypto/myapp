import 'catalog.dart';
import 'dates.dart';
import 'models.dart';

/// Everything shown on the dashboard and in reports comes from this class, so
/// every screen and export always shows the same totals.
class Totals {
  Totals(Iterable<Entry> entries) {
    for (final e in entries) {
      byKind[e.kind] = byKind[e.kind]! + e.total;
      paid += e.paid;
      pending += e.remaining;
      count++;
    }
  }
  final Map<Kind, int> byKind = {for (final k in Kind.values) k: 0};
  int paid = 0, pending = 0, count = 0;

  int get material => byKind[Kind.material]!;
  int get labour => byKind[Kind.labour]!;
  int get other => byKind[Kind.other]!;
  int get grand => material + labour + other;
}

/// Totals per category (largest first).
List<MapEntry<String, int>> byCategory(Iterable<Entry> entries) {
  final m = <String, int>{};
  for (final e in entries) {
    m[e.category] = (m[e.category] ?? 0) + e.total;
  }
  return m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
}

/// Groups entries by day (or month), newest first.
List<MapEntry<DateTime, List<Entry>>> groupByDate(Iterable<Entry> entries, {bool month = false}) {
  final m = <DateTime, List<Entry>>{};
  for (final e in entries) {
    m.putIfAbsent(month ? monthStart(e.date) : e.date, () => []).add(e);
  }
  return m.entries.toList()..sort((a, b) => b.key.compareTo(a.key));
}

enum Every {
  day('Last 7 days'),
  week('Last 6 weeks'),
  month('Last 6 months');

  const Every(this.period);
  final String period;
}

class Bucket {
  Bucket(this.from, this.to, this.label, this.longLabel);
  final DateTime from, to;
  final String label, longLabel;
  int value = 0;
}

/// The last 7 days, 6 weeks or 6 months, ending at [end].
List<Bucket> buckets(Iterable<Entry> entries, Every step, DateTime end) {
  final list = switch (step) {
    Every.day => [
      for (var i = 6; i >= 0; i--)
        () {
          final d = addDays(end, -i);
          return Bucket(d, d, weekday(d), friendlyDay(d));
        }(),
    ],
    Every.week => [
      for (var i = 5; i >= 0; i--)
        () {
          final a = addDays(weekStart(end), -7 * i), b = addDays(a, 6);
          return Bucket(a, b, shortDay(a), '${shortDay(a)} to ${shortDay(b)}');
        }(),
    ],
    Every.month => [
      for (var i = 5; i >= 0; i--)
        () {
          final a = DateTime(end.year, end.month - i);
          return Bucket(a, DateTime(a.year, a.month + 1, 0), monthShort(a), monthLabel(a));
        }(),
    ],
  };
  for (final e in entries) {
    for (final b in list) {
      if (!e.date.isBefore(b.from) && !e.date.isAfter(b.to)) b.value += e.total;
    }
  }
  return list;
}

/// Splits [cells] bricks between [parts] in proportion. Any non-zero part gets
/// at least one brick. [whole] is what a full wall stands for.
List<int> brickCounts(List<int> parts, int whole, int cells) {
  final sum = parts.fold(0, (a, b) => a + b);
  if (sum == 0) return List.filled(parts.length, 0);
  final base = whole > sum ? whole : sum;
  final nonZero = parts.where((p) => p > 0).length;
  final filled = (cells * (sum / base)).round().clamp(nonZero, cells);
  final out = [for (final p in parts) p == 0 ? 0 : (filled * (p / sum)).floor().clamp(1, filled)];
  while (out.fold(0, (a, b) => a + b) != filled) {
    final grow = out.fold(0, (a, b) => a + b) < filled;
    var best = 0;
    double gap(int i) => filled * (parts[i] / sum) - out[i];
    for (var i = 0; i < parts.length; i++) {
      if (grow ? gap(i) > gap(best) : out[i] > out[best]) best = i;
    }
    out[best] += grow ? 1 : -1;
  }
  return out;
}

/// The most-used categories, each with its latest entry to copy details from.
List<Entry> frequent(List<Entry> entries, Kind kind, {int max = 5}) {
  final count = <String, int>{};
  final latest = <String, Entry>{};
  for (final e in entries.where((e) => e.kind == kind)) {
    final k = '${e.category}|${e.name.toLowerCase()}|${e.unit}';
    count[k] = (count[k] ?? 0) + 1;
    final l = latest[k];
    if (l == null || e.created > l.created) latest[k] = e;
  }
  final keys = count.keys.toList()
    ..sort((a, b) {
      final c = count[b]!.compareTo(count[a]!);
      return c != 0 ? c : latest[b]!.created.compareTo(latest[a]!.created);
    });
  return [for (final k in keys.take(max)) latest[k]!];
}

/// An existing entry that looks the same as [e], to stop double entry.
Entry? findDuplicate(Iterable<Entry> entries, Entry e) => entries
    .where(
      (x) =>
          x.id != e.id &&
          x.kind == e.kind &&
          x.date == e.date &&
          x.category == e.category &&
          x.total == e.total &&
          x.name.trim().toLowerCase() == e.name.trim().toLowerCase(),
    )
    .firstOrNull;
