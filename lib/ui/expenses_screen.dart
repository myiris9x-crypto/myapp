import 'package:flutter/material.dart';

import '../app_state.dart';
import '../core/calc.dart';
import '../core/catalog.dart';
import '../core/dates.dart';
import '../core/money.dart';
import 'charts.dart';
import 'entries_screen.dart';
import 'entry_detail.dart';
import 'entry_form.dart';
import 'theme.dart';
import 'widgets.dart';

/// Daily book on one side, the Other expenses list on the other.
class ExpensesView extends StatefulWidget {
  const ExpensesView({super.key});
  @override
  State<ExpensesView> createState() => _ExpensesViewState();
}

class _ExpensesViewState extends State<ExpensesView> {
  bool daily = true;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
        child: SizedBox(
          width: 688,
          child: SegmentedButton<bool>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              minimumSize: const Size(0, 46),
              textStyle: const TextStyle(fontFamily: 'Mukta', fontSize: 16, fontWeight: FontWeight.w600),
            ),
            segments: const [
              ButtonSegment(value: true, label: Text('Day by day')),
              ButtonSegment(value: false, label: Text('Other expenses')),
            ],
            selected: {daily},
            onSelectionChanged: (s) => setState(() => daily = s.first),
          ),
        ),
      ),
      Expanded(child: daily ? const DailyView() : const EntriesView(kind: Kind.other)),
    ],
  );
}

class DailyView extends StatefulWidget {
  const DailyView({super.key});
  @override
  State<DailyView> createState() => _DailyViewState();
}

class _DailyViewState extends State<DailyView> {
  DateTime? _picked;
  Span? range;

  /// Follows the calendar, so leaving the app open overnight still shows today.
  DateTime get day => _picked ?? today();

  void go(DateTime d) => setState(() {
    _picked = d == today() ? null : d;
    range = null;
  });

  Future<void> pickRange() async {
    final r = await showDateRangePicker(
      context: context,
      firstDate: firstDate,
      lastDate: lastDate,
      initialEntryMode: DatePickerEntryMode.calendarOnly,
    );
    if (r != null) setState(() => range = Span.custom(dayOf(r.start), dayOf(r.end)));
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = Palette.of(context), text = Theme.of(context).textTheme;
    final list = [...app.inSpan(range ?? Span.day(day))];
    final t = Totals(list), week = Span.week(day);
    Widget total(String label, int v) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: p.muted, fontSize: 14),
          ),
          Amount(v, size: 19),
        ],
      ),
    );
    return PageBody(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
        children: [
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: range != null
                ? Row(
                    children: [
                      const SizedBox(width: 12),
                      Expanded(child: Text(range!.label, style: text.titleMedium)),
                      TextButton(onPressed: () => go(today()), child: const Text('Back to today')),
                    ],
                  )
                : Row(
                    children: [
                      IconButton(
                        tooltip: 'Previous day',
                        onPressed: () => go(addDays(day, -1)),
                        icon: const Icon(Icons.chevron_left_rounded, size: 30),
                      ),
                      Expanded(
                        child: TextButton.icon(
                          onPressed: () async {
                            final d = await pickDay(context, day);
                            if (d != null) go(d);
                          },
                          icon: const Icon(Icons.calendar_today_rounded, size: 18),
                          label: Text(friendlyDay(day), textAlign: TextAlign.center),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next day',
                        onPressed: () => go(addDays(day, 1)),
                        icon: const Icon(Icons.chevron_right_rounded, size: 30),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          if (range == null) ...[
            Panel(
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      total(day == today() ? 'Today' : 'This day', t.grand),
                      const SizedBox(width: 10),
                      total('${shortDay(week.from!)} to ${shortDay(week.to!)}', Totals(app.inSpan(week)).grand),
                      const SizedBox(width: 10),
                      total(monthLabel(day), Totals(app.inSpan(Span.month(day))).grand),
                    ],
                  ),
                  if (app.project.dailyLimit > 0) ...[
                    const Divider(height: 24),
                    _Limit(t.grand, app.project.dailyLimit),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final k in Kind.values) ...[
                  if (k != Kind.material) const SizedBox(width: 10),
                  Expanded(
                    child: AddKindButton(k, onTap: () => openForm(context, k, date: day)),
                  ),
                ],
              ],
            ),
          ] else
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Total for these dates', style: TextStyle(color: p.muted)),
                  Amount(t.grand, size: 28),
                  const SizedBox(height: 12),
                  SplitBar(parts: [for (final k in Kind.values) (k.plural, t.byKind[k]!, p.kind(k))]),
                ],
              ),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: pickRange,
              icon: const Icon(Icons.date_range_rounded, size: 20),
              label: const Text('Choose a date range'),
            ),
          ),
          if (list.isEmpty)
            EmptyState(
              icon: Icons.event_note_rounded,
              title: range != null ? 'Nothing spent on these dates' : 'Nothing added for this day',
              text: range != null
                  ? 'Choose other dates to see more.'
                  : 'Tap Material, Labour or Other above to add it.',
            )
          else if (range == null)
            EntryGroup(list, onTap: (e) => openDetail(context, e))
          else
            for (final g in groupByDate(list)) ...[
              DayHeader(g.key, g.value),
              EntryGroup(g.value, onTap: (e) => openDetail(context, e)),
            ],
        ],
      ),
    );
  }
}

class _Limit extends StatelessWidget {
  const _Limit(this.spent, this.limit);
  final int spent, limit;
  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context), over = spent > limit;
    return Row(
      children: [
        Icon(over ? Icons.warning_rounded : Icons.check_circle_rounded, size: 20, color: over ? p.bad : p.good),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            over
                ? '${rupees(spent - limit)} over the daily limit of ${rupees(limit)}'
                : '${rupees(limit - spent)} left of the daily limit of ${rupees(limit)}',
          ),
        ),
      ],
    );
  }
}

class AddKindButton extends StatelessWidget {
  const AddKindButton(this.kind, {super.key, required this.onTap});
  final Kind kind;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Add ${kind.label} expense',
    excludeSemantics: true,
    child: Panel(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
      child: Column(
        children: [
          KindIcon(kind, size: 46),
          const SizedBox(height: 8),
          FittedBox(child: Text('+ ${kind.label}', style: Theme.of(context).textTheme.titleMedium)),
        ],
      ),
    ),
  );
}
