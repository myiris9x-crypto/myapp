import 'package:flutter/material.dart';

import '../app_state.dart';
import '../core/calc.dart';
import '../core/catalog.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../core/money.dart';
import 'entry_detail.dart';
import 'entry_form.dart';
import 'theme.dart';
import 'widgets.dart';

/// Everything a person might type to find an entry.
bool matches(Entry e, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  final hay = '${e.category} ${e.name} ${e.party} ${e.notes} ${e.total ~/ 100} ${rupees(e.total)} ${dayLabel(e.date)}'
      .toLowerCase();
  return q.split(RegExp(r'\s+')).every(hay.contains);
}

/// Searchable, filterable list. Used for Materials, Labour and Other expenses,
/// and (with no [kind]) for searching the whole project.
class EntriesView extends StatefulWidget {
  const EntriesView({super.key, this.kind, this.autofocus = false, this.status});
  final Kind? kind;
  final bool autofocus;
  final PayStatus? status;
  @override
  State<EntriesView> createState() => _EntriesViewState();
}

class _EntriesViewState extends State<EntriesView> {
  final search = TextEditingController();
  Span span = Span.all;
  String? category;
  late bool dueOnly = widget.status == PayStatus.unpaid;

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void clear() => setState(() {
    search.clear();
    span = Span.all;
    category = null;
    dueOnly = false;
  });

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), kind = widget.kind, p = Palette.of(context);
    final all = [...(kind == null ? app.entries : app.of(kind))];
    final list = [
      for (final e in all)
        if (span.has(e.date) &&
            (category == null || e.category == category) &&
            (!dueOnly || e.remaining > 0) &&
            matches(e, search.text))
          e,
    ];
    final filtered = list.length != all.length || !span.isAll || category != null || dueOnly;
    final t = Totals(list), days = groupByDate(list), quick = kind == null ? const <Entry>[] : frequent(all, kind);
    final cats = {for (final e in all) e.category}.toList()..sort();

    return PageBody(
      child: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            sliver: SliverList.list(
              children: [
                if (kind != null) ...[
                  Panel(
                    child: Row(
                      children: [
                        Expanded(child: _Figure(filtered ? 'Total for this list' : 'Total spent', t.grand)),
                        const SizedBox(width: 12),
                        Expanded(child: _Figure('Still to pay', t.pending, color: t.pending > 0 ? p.bad : null)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () => openForm(context, kind),
                    icon: const Icon(Icons.add_rounded),
                    label: Text(switch (kind) {
                      Kind.material => 'Add material',
                      Kind.labour => 'Add labour payment',
                      Kind.other => 'Add other expense',
                    }),
                  ),
                  const SizedBox(height: 12),
                ],
                if (all.isNotEmpty)
                  TextField(
                    controller: search,
                    autofocus: widget.autofocus,
                    onChanged: (_) => setState(() {}),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Search name, shop, note or amount',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: search.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () => setState(search.clear),
                            ),
                    ),
                  ),
              ],
            ),
          ),
          if (all.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  children: [
                    SpanPicker(value: span, onChanged: (s) => setState(() => span = s)),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          FilterChip(
                            avatar: const Icon(Icons.schedule_rounded, size: 18),
                            label: const Text('Not fully paid'),
                            selected: dueOnly,
                            onSelected: (v) => setState(() => dueOnly = v),
                          ),
                          for (final c in cats)
                            Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: FilterChip(
                                label: Text(c),
                                selected: category == c,
                                onSelected: (v) => setState(() => category = v ? c : null),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (quick.isNotEmpty && !filtered)
            SliverToBoxAdapter(
              child: Padding(padding: const EdgeInsets.only(top: 14), child: QuickAdd(quick)),
            ),
          if (kind == null && list.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                child: Text(
                  '${list.length} ${list.length == 1 ? 'entry' : 'entries'}, ${rupees(t.grand)}'
                  '${t.pending > 0 ? ', ${rupees(t.pending)} still to pay' : ''}',
                  style: TextStyle(color: p.muted),
                ),
              ),
            ),
          if (list.isEmpty)
            SliverToBoxAdapter(
              child: all.isEmpty
                  ? EmptyState(
                      icon: kind?.icon ?? Icons.search_rounded,
                      title: switch (kind) {
                        Kind.material => 'No materials yet',
                        Kind.labour => 'No labour payments yet',
                        Kind.other => 'No other expenses yet',
                        null => 'Nothing saved yet',
                      },
                      text: switch (kind) {
                        Kind.material => 'Add cement, sand, bricks and anything else you buy.',
                        Kind.labour => 'Add mistri, mazdoor and other workers with their daily wage.',
                        Kind.other => 'Add JCB, water tanker, transport, fees and similar costs.',
                        null => 'Entries you add will show up here.',
                      },
                    )
                  : EmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'No entries match',
                      text: 'Try a different word, date or category.',
                      action: OutlinedButton(onPressed: clear, child: const Text('Clear filters')),
                    ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
              sliver: SliverList.builder(
                itemCount: days.length,
                itemBuilder: (c, i) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DayHeader(days[i].key, days[i].value),
                    EntryGroup(days[i].value, onTap: (e) => openDetail(context, e)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class DayHeader extends StatelessWidget {
  const DayHeader(this.day, this.entries, {super.key});
  final DateTime day;
  final List<Entry> entries;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
    child: Row(
      children: [
        Expanded(
          child: Text(friendlyDay(day), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
        ),
        Text(
          rupees(Totals(entries).grand),
          style: TextStyle(color: Palette.of(context).muted, fontWeight: FontWeight.w600, fontFeatures: tabular),
        ),
      ],
    ),
  );
}

/// One-tap shortcuts for things bought or paid often.
class QuickAdd extends StatelessWidget {
  const QuickAdd(this.items, {super.key, this.beforeOpen, this.date});
  final List<Entry> items;
  final VoidCallback? beforeOpen;
  final DateTime? date;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 4),
        child: Text('Add again', style: Theme.of(context).textTheme.titleMedium),
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            for (final e in items)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ActionChip(
                  avatar: Icon(iconFor(e.kind, e.category), size: 19, color: Palette.of(context).kind(e.kind)),
                  label: Text(e.kind == Kind.other ? e.title : '${e.title} ${rupees(e.rate)}'),
                  onPressed: () {
                    final nav = Navigator.of(context, rootNavigator: true);
                    beforeOpen?.call();
                    nav.push(
                      MaterialPageRoute<void>(
                        builder: (_) => EntryForm(kind: e.kind, copy: e, date: date ?? today()),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

class _Figure extends StatelessWidget {
  const _Figure(this.label, this.value, {this.color});
  final String label;
  final int value;
  final Color? color;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: TextStyle(color: Palette.of(context).muted)),
      Amount(value, size: 24, color: color),
    ],
  );
}

class SearchScreen extends StatelessWidget {
  const SearchScreen({super.key, this.dueOnly = false});
  final bool dueOnly;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(dueOnly ? 'Pending payments' : 'Search')),
    body: EntriesView(autofocus: !dueOnly, status: dueOnly ? PayStatus.unpaid : null),
  );
}
