import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../core/calc.dart';
import '../core/catalog.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../core/money.dart';
import '../report/pdf_report.dart';
import '../report/report_data.dart';
import '../report/xlsx.dart';
import 'charts.dart';
import 'dashboard_screen.dart';
import 'entries_screen.dart';
import 'theme.dart';
import 'widgets.dart';

enum _Tab {
  summary('Summary'),
  category('Category'),
  monthly('Monthly'),
  daily('Daily'),
  paid('Paid and unpaid');

  const _Tab(this.label);
  final String label;
}

class ReportsView extends StatefulWidget {
  const ReportsView({super.key});
  @override
  State<ReportsView> createState() => _ReportsViewState();
}

class _ReportsViewState extends State<ReportsView> {
  Span span = Span.all;
  _Tab tab = _Tab.summary;
  Every step = Every.month;
  bool busy = false;

  Future<void> export(BuildContext button, ReportData r, bool pdf) async {
    setState(() => busy = true);
    final device = AppScope.read(context).device, origin = originOf(button);
    try {
      final Uint8List bytes = pdf ? await buildPdf(r) : buildXlsx(r);
      await device.share(
        '${r.fileName}.${pdf ? 'pdf' : 'xlsx'}',
        bytes,
        pdf ? 'application/pdf' : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        origin,
      );
    } catch (_) {
      if (mounted) toast(context, 'Could not make the report. Check that your phone has free storage.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = Palette.of(context), text = Theme.of(context).textTheme;
    final r = ReportData(app.project, span, app.entries), t = r.totals;
    const gap = SizedBox(height: 12);
    Widget card(String title, Widget child) => Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: text.titleLarge),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
    final split = SplitBar(parts: [for (final k in Kind.values) (k.plural, t.byKind[k]!, p.kind(k))]);

    final content = switch (tab) {
      _Tab.summary => [
        card(
          'Overall construction cost',
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Amount(t.grand, size: 34), const SizedBox(height: 10), split],
          ),
        ),
        gap,
        if (app.project.budget > 0) ...[
          card(
            'Budget and actual cost',
            SplitBar(
              parts: [
                if (r.totalToDate <= app.project.budget) ...[
                  ('Spent so far, all dates', r.totalToDate, p.material),
                  ('Budget left', app.project.budget - r.totalToDate, p.line),
                ] else ...[
                  ('Budget', app.project.budget, p.material),
                  ('Over budget', r.totalToDate - app.project.budget, p.bad),
                ],
              ],
            ),
          ),
          gap,
        ],
        card(
          'Spending over time',
          Column(
            children: [
              StepPicker(value: step, onChanged: (s) => setState(() => step = s)),
              const SizedBox(height: 14),
              ColumnChart(data: buckets(app.entries, step, today()), period: step.period, color: p.labour),
            ],
          ),
        ),
      ],
      _Tab.category => [
        for (final k in Kind.values)
          if (t.byKind[k]! > 0) ...[
            card(
              k.plural,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Amount(t.byKind[k]!, size: 26),
                  const SizedBox(height: 8),
                  CategoryBars(rows: r.categories(k), kind: k),
                ],
              ),
            ),
            gap,
          ],
      ],
      _Tab.monthly => [_DateTable(r.months, month: true)],
      _Tab.daily => [_DateTable(r.days, month: false)],
      _Tab.paid => [
        card('Paid and unpaid', SplitBar(parts: [('Paid', t.paid, p.good), ('Still to pay', t.pending, p.bad)])),
        gap,
        card(
          'Number of entries',
          Column(
            children: [
              for (final s in PayStatus.values)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Expanded(child: Text(s.label)),
                      Text('${r.countPaid(s)}', style: text.titleMedium),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (r.pending.isNotEmpty) ...[
          gap,
          OutlinedButton(
            onPressed: () =>
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SearchScreen(dueOnly: true))),
            child: const Text('See pending payments'),
          ),
        ],
      ],
    };

    return PageBody(
      child: ListView(
        padding: const EdgeInsets.only(bottom: 110),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: [
                for (final pdf in const [true, false]) ...[
                  if (!pdf) const SizedBox(width: 12),
                  Expanded(
                    child: Builder(
                      builder: (b) => OutlinedButton.icon(
                        onPressed: busy || r.entries.isEmpty ? null : () => export(b, r, pdf),
                        icon: Icon(pdf ? Icons.picture_as_pdf_rounded : Icons.table_chart_rounded),
                        label: Text(pdf ? 'PDF report' : 'Excel file'),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Row(
              children: [
                for (final x in _Tab.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(x.label),
                      selected: tab == x,
                      onSelected: (_) => setState(() => tab = x),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SpanPicker(value: span, onChanged: (s) => setState(() => span = s)),
          ),
          if (r.entries.isEmpty)
            EmptyState(
              icon: Icons.bar_chart_rounded,
              title: span.isAll ? 'No reports yet' : 'Nothing spent in this period',
              text: span.isAll
                  ? 'Reports appear after you add your first expense.'
                  : 'Choose other dates to see a report.',
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: content),
            ),
        ],
      ),
    );
  }
}

class _DateTable extends StatelessWidget {
  const _DateTable(this.rows, {required this.month});
  final List<(DateTime, Totals)> rows;
  final bool month;
  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (i, (d, t)) in rows.indexed) ...[
            if (i > 0) const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          month ? monthLabel(d) : friendlyDay(d),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      Amount(t.grand, size: 18),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 14,
                    runSpacing: 2,
                    children: [
                      for (final k in Kind.values)
                        if (t.byKind[k]! > 0)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(color: p.kind(k), borderRadius: BorderRadius.circular(2)),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                '${k.label} ${rupees(t.byKind[k]!)}',
                                style: TextStyle(fontSize: 14, color: p.muted),
                              ),
                            ],
                          ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
