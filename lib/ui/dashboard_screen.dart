import 'package:flutter/material.dart';

import '../app_state.dart';
import '../core/calc.dart';
import '../core/catalog.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../core/money.dart';
import 'charts.dart';
import 'entries_screen.dart';
import 'entry_detail.dart';
import 'settings_screen.dart';
import 'theme.dart';
import 'widgets.dart';

class DashboardView extends StatelessWidget {
  const DashboardView({super.key, required this.openTab});
  final ValueChanged<int> openTab;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), t = app.totals, p = Palette.of(context), text = Theme.of(context).textTheme;
    final recent = [...app.entries]..sort((a, b) => b.created.compareTo(a.created));
    const gap = SizedBox(height: 12);
    return PageBody(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
        children: [
          _Hero(t, app.project, openTab: openTab),
          gap,
          if (app.overDailyLimit) ...[
            _Notice(
              icon: Icons.warning_rounded,
              text:
                  'Today’s spending is ${rupees(app.todayTotal)}. '
                  'That is ${rupees(app.todayTotal - app.project.dailyLimit)} over your daily limit.',
              onTap: () => openTab(3),
            ),
            gap,
          ],
          if (app.backupDue) ...[
            _Notice(
              icon: Icons.backup_rounded,
              text: app.lastBackup == null
                  ? 'You have not saved a backup yet. Tap to save one.'
                  : 'Last backup was on ${dayLabel(app.lastBackup!)}. Tap to save a new one.',
              onTap: () => openSettings(context),
            ),
            gap,
          ],
          Panel(
            onTap: () => openTab(3),
            child: Row(
              children: [
                const Icon(Icons.today_rounded),
                const SizedBox(width: 12),
                Expanded(child: Text('Spent today', style: text.titleMedium)),
                Amount(app.todayTotal, size: 20),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
          gap,
          _CostChart(Kind.material, 'Material cost'),
          gap,
          _CostChart(Kind.labour, 'Labour cost'),
          gap,
          Panel(
            color: p.hero,
            padding: const EdgeInsets.all(20),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Colors.white),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final k in Kind.values)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(k.plural, style: const TextStyle(color: Color(0xFFC3E8D3))),
                          ),
                          Text(rupees(t.byKind[k]!), style: const TextStyle(fontFeatures: tabular)),
                        ],
                      ),
                    ),
                  const Divider(color: Color(0xFF2C6049), height: 18),
                  const Text('Total construction cost', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                  Amount(t.grand, size: 36, color: Colors.white),
                ],
              ),
            ),
          ),
          if (t.pending > 0) ...[
            gap,
            Panel(
              onTap: () => Navigator.of(
                context,
              ).push(MaterialPageRoute<void>(builder: (_) => const SearchScreen(dueOnly: true))),
              child: Row(
                children: [
                  Icon(Icons.schedule_rounded, color: p.bad),
                  const SizedBox(width: 12),
                  Expanded(child: Text('Still to pay', style: text.titleMedium)),
                  Amount(t.pending, size: 20, color: p.bad),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ],
          const SizedBox(height: 22),
          Text('Recently added', style: text.titleLarge),
          const SizedBox(height: 8),
          if (recent.isEmpty)
            const EmptyState(
              icon: Icons.add_circle_outline_rounded,
              title: 'Add your first expense',
              text: 'Tap the green + button and choose Material, Labour or Other.',
            )
          else
            EntryGroup(recent.take(5).toList(), showDate: true, onTap: (e) => openDetail(context, e)),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero(this.t, this.project, {required this.openTab});
  final Totals t;
  final Project project;
  final ValueChanged<int> openTab;

  @override
  Widget build(BuildContext context) {
    const soft = Color(0xFFC3E8D3);
    final budget = project.budget, over = t.grand - budget;
    return Material(
      color: Palette.of(context).hero,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Total cost so far', style: TextStyle(color: soft, fontSize: 16)),
            Amount(t.grand, size: 44, color: Colors.white),
            const SizedBox(height: 10),
            BrickWall(parts: [t.material, t.labour, t.other], budget: budget),
            const SizedBox(height: 8),
            InkWell(
              onTap: () => editProject(context, project),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        budget == 0
                            ? 'Set a budget to see how much is left'
                            : over > 0
                            ? '${rupees(over)} over the ${rupees(budget)} budget'
                            : '${rupees(-over)} left of the ${rupees(budget)} budget',
                        style: TextStyle(
                          color: budget > 0 && over > 0 ? const Color(0xFFFFB4A8) : soft,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const Icon(Icons.edit_rounded, size: 17, color: soft),
                  ],
                ),
              ),
            ),
            const Divider(color: Color(0xFF285A43), height: 16),
            for (final k in Kind.values)
              InkWell(
                onTap: () => openTab(k.index + 1),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Container(
                        width: 22,
                        height: 11,
                        decoration: BoxDecoration(color: Palette.dark.kind(k), borderRadius: BorderRadius.circular(2)),
                      ),
                      const SizedBox(width: 12),
                      Text(k.plural, style: const TextStyle(color: Colors.white, fontSize: 17)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Amount(t.byKind[k]!, size: 21, color: Colors.white, align: Alignment.centerRight),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text, required this.onTap});
  final IconData icon;
  final String text;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Panel(
      color: p.warnBg,
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, color: p.warn),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: p.warn, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

class _CostChart extends StatefulWidget {
  const _CostChart(this.kind, this.title);
  final Kind kind;
  final String title;
  @override
  State<_CostChart> createState() => _CostChartState();
}

class _CostChartState extends State<_CostChart> {
  Every step = Every.day;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), all = app.of(widget.kind).toList();
    final data = buckets(all, step, today());
    final shown = all.where((e) => !e.date.isBefore(data.first.from) && !e.date.isAfter(data.last.to));
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          StepPicker(value: step, onChanged: (s) => setState(() => step = s)),
          const SizedBox(height: 14),
          ColumnChart(data: data, period: step.period, color: Palette.of(context).kind(widget.kind)),
          if (shown.isNotEmpty) ...[
            const Divider(height: 26),
            CategoryBars(rows: byCategory(shown), kind: widget.kind, max: 5),
          ],
        ],
      ),
    );
  }
}

class StepPicker extends StatelessWidget {
  const StepPicker({super.key, required this.value, required this.onChanged});
  final Every value;
  final ValueChanged<Every> onChanged;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: SegmentedButton<Every>(
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        textStyle: const TextStyle(fontFamily: 'Mukta', fontSize: 15, fontWeight: FontWeight.w600),
      ),
      segments: const [
        ButtonSegment(value: Every.day, label: Text('Daily')),
        ButtonSegment(value: Every.week, label: Text('Weekly')),
        ButtonSegment(value: Every.month, label: Text('Monthly')),
      ],
      selected: {value},
      onSelectionChanged: (s) => onChanged(s.first),
    ),
  );
}
