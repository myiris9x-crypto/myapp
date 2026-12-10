import 'package:flutter/material.dart';

import '../core/catalog.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../core/money.dart';
import 'theme.dart';

const tabular = [FontFeature.tabularFigures()];

/// Keeps content a comfortable width on iPads.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: child),
  );
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color, this.onTap});
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: color ?? Theme.of(context).colorScheme.surface,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: color == null ? BorderSide(color: Palette.of(context).line) : BorderSide.none,
    ),
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// An amount that shrinks to fit rather than being cut off.
class Amount extends StatelessWidget {
  const Amount(this.paise, {super.key, this.size = 17, this.color, this.weight = FontWeight.w700, this.align});
  final int paise;
  final double size;
  final Color? color;
  final FontWeight weight;
  final Alignment? align;
  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: align ?? Alignment.centerLeft,
    child: Text(
      rupees(paise),
      maxLines: 1,
      style: TextStyle(fontSize: size, fontWeight: weight, color: color, height: 1.2, fontFeatures: tabular),
    ),
  );
}

class StatusTag extends StatelessWidget {
  const StatusTag(this.entry, {super.key});
  final Entry entry;
  @override
  Widget build(BuildContext context) {
    final s = entry.status, c = Palette.of(context).status(s);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          switch (s) {
            PayStatus.paid => Icons.check_circle_rounded,
            PayStatus.partial => Icons.timelapse_rounded,
            PayStatus.unpaid => Icons.error_rounded,
          },
          size: 15,
          color: c,
        ),
        const SizedBox(width: 4),
        Text(
          s == PayStatus.partial ? '${rupees(entry.remaining)} due' : s.label,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c),
        ),
      ],
    );
  }
}

class KindIcon extends StatelessWidget {
  const KindIcon(this.kind, {super.key, this.category, this.size = 42});
  final Kind kind;
  final String? category;
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = Palette.of(context).kind(kind);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: c.withValues(alpha: .13), borderRadius: BorderRadius.circular(size * .28)),
      child: Icon(category == null ? kind.icon : iconFor(kind, category!), color: c, size: size * .54),
    );
  }
}

class EntryTile extends StatelessWidget {
  const EntryTile(this.entry, {super.key, required this.onTap, this.showDate = false});
  final Entry entry;
  final VoidCallback onTap;
  final bool showDate;
  @override
  Widget build(BuildContext context) {
    final e = entry;
    final sub = [
      if (showDate) friendlyDay(e.date),
      if (e.working.isNotEmpty) e.working else if (e.name.isNotEmpty) e.category,
    ].join('\n');
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            KindIcon(e.kind, category: e.category),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    e.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (sub.isNotEmpty)
                    Text(sub, style: TextStyle(fontSize: 14, height: 1.35, color: Palette.of(context).muted)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 130),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Amount(e.total, align: Alignment.centerRight),
                  const SizedBox(height: 2),
                  FittedBox(fit: BoxFit.scaleDown, child: StatusTag(e)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A card holding a list of entries with lines between them.
class EntryGroup extends StatelessWidget {
  const EntryGroup(this.entries, {super.key, required this.onTap, this.showDate = false});
  final List<Entry> entries;
  final void Function(Entry) onTap;
  final bool showDate;
  @override
  Widget build(BuildContext context) => Panel(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (final (i, e) in entries.indexed) ...[
          if (i > 0) const Divider(indent: 68),
          EntryTile(e, onTap: () => onTap(e), showDate: showDate),
        ],
      ],
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.text, this.action});
  final IconData icon;
  final String title, text;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 36),
    child: Column(
      children: [
        Icon(icon, size: 44, color: Palette.of(context).muted),
        const SizedBox(height: 10),
        Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(color: Palette.of(context).muted),
        ),
        if (action != null) ...[const SizedBox(height: 16), action!],
      ],
    ),
  );
}

Future<bool> confirm(BuildContext context, String title, String text, String yes, {bool danger = true}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(
            style: danger
                ? FilledButton.styleFrom(
                    backgroundColor: Theme.of(c).colorScheme.error,
                    foregroundColor: Theme.of(c).colorScheme.surface,
                  )
                : null,
            onPressed: () => Navigator.pop(c, true),
            child: Text(yes),
          ),
        ],
      ),
    ) ??
    false;

void toast(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..clearSnackBars()
  ..showSnackBar(SnackBar(content: Text(text)));

final firstDate = DateTime(2000);
DateTime get lastDate => DateTime(DateTime.now().year + 2, 12, 31);

Future<DateTime?> pickDay(BuildContext context, DateTime initial) => showDatePicker(
  context: context,
  initialDate: initial,
  firstDate: firstDate,
  lastDate: lastDate,
  initialEntryMode: DatePickerEntryMode.calendarOnly,
);

/// Where an iPad should attach the share sheet.
Rect originOf(BuildContext context) {
  final b = context.findRenderObject() as RenderBox?;
  return b == null ? const Rect.fromLTWH(0, 0, 10, 10) : b.localToGlobal(Offset.zero) & b.size;
}

/// Chips for choosing a time period.
class SpanPicker extends StatelessWidget {
  const SpanPicker({super.key, required this.value, required this.onChanged});
  final Span value;
  final ValueChanged<Span> onChanged;
  @override
  Widget build(BuildContext context) {
    final t = today();
    final options = [Span.all, Span.week(t), Span.month(t), Span.lastMonth(t)];
    final custom = options.every((o) => o.label != value.label);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          for (final o in options)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(o.label),
                selected: o.label == value.label,
                onSelected: (_) => onChanged(o),
              ),
            ),
          ChoiceChip(
            avatar: const Icon(Icons.date_range_rounded, size: 18),
            label: Text(custom ? value.label : 'Choose dates'),
            selected: custom,
            onSelected: (_) async {
              final r = await showDateRangePicker(
                context: context,
                firstDate: firstDate,
                lastDate: lastDate,
                initialEntryMode: DatePickerEntryMode.calendarOnly,
                initialDateRange: custom ? DateTimeRange(start: value.from!, end: value.to!) : null,
              );
              if (r != null) onChanged(Span.custom(dayOf(r.start), dayOf(r.end)));
            },
          ),
        ],
      ),
    );
  }
}
