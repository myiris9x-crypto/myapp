import '../core/calc.dart';
import '../core/catalog.dart';
import '../core/dates.dart';
import '../core/models.dart';

/// The figures behind the Reports screen, the PDF and the Excel file.
class ReportData {
  ReportData(this.project, this.span, List<Entry> all)
    : entries = all.where((e) => span.has(e.date)).toList()
        ..sort((a, b) {
          final c = a.date.compareTo(b.date);
          return c != 0 ? c : a.created.compareTo(b.created);
        }),
      totalToDate = Totals(all).grand;

  final Project project;
  final Span span;
  final List<Entry> entries;

  /// Budget is compared with all spending, not only the chosen dates.
  final int totalToDate;

  late final totals = Totals(entries);
  late final days = [for (final g in groupByDate(entries)) (g.key, Totals(g.value))];
  late final months = [for (final g in groupByDate(entries, month: true)) (g.key, Totals(g.value))];
  late final pending = entries.where((e) => e.remaining > 0).toList();
  List<Entry> of(Kind k) => entries.where((e) => e.kind == k).toList();
  List<MapEntry<String, int>> categories(Kind k) => byCategory(of(k));
  int countPaid(PayStatus s) => entries.where((e) => e.status == s).length;

  String get fileName {
    final p = project.name.replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true), '_');
    return '${p}_Report_${dateKey(today())}';
  }
}
